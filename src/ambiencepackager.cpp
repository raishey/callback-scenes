// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

#include "ambiencepackager.h"
#include "ambiencemanager.h"

#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QImageReader>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QTextStream>
#include <QUrl>
#include <QtMath>

namespace {

QString dataRoot()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
           + QStringLiteral("/callback-scenes");
}

bool writeTextFile(const QString &path, const QString &text, QString *error)
{
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
        if (error)
            *error = QStringLiteral("Cannot write %1: %2").arg(path, f.errorString());
        return false;
    }
    QTextStream out(&f);
    out.setCodec("UTF-8");
    out << text;
    out.flush();
    f.close();
    return true;
}

QColor mix(const QColor &a, const QColor &b, qreal t)
{
    return QColor::fromRgbF(a.redF() * (1 - t) + b.redF() * t,
                            a.greenF() * (1 - t) + b.greenF() * t,
                            a.blueF() * (1 - t) + b.blueF() * t);
}

QColor withLightness(const QColor &c, qreal l, qreal minSat = 0.0)
{
    qreal h = c.hslHueF();
    if (h < 0)
        h = 0;
    const qreal s = qMax(c.hslSaturationF(), minSat);
    return QColor::fromHslF(h, qMin<qreal>(s, 1.0), qBound<qreal>(0.0, l, 1.0));
}

const QStringList kImageFilters = QStringList()
    << QStringLiteral("*.jpg") << QStringLiteral("*.jpeg") << QStringLiteral("*.png")
    << QStringLiteral("*.JPG") << QStringLiteral("*.JPEG") << QStringLiteral("*.PNG");
}

AmbiencePackager::AmbiencePackager(AmbienceManager *manager, QObject *parent)
    : QObject(parent)
    , m_manager(manager)
{
    refreshImages();
}

QVariantList AmbiencePackager::images() const { return m_images; }

QString AmbiencePackager::exportRoot() const
{
    return dataRoot() + QStringLiteral("/exports");
}

void AmbiencePackager::refreshImages()
{
    m_images.clear();
    QStringList roots;
    const QString pictures = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
    if (!pictures.isEmpty())
        roots << pictures;
    roots << QDir::homePath() + QStringLiteral("/Pictures");

    // Removable media: SD card and USB mass storage.
    const QStringList mediaRoots = QStringList()
        << QStringLiteral("/run/media/defaultuser") << QStringLiteral("/run/media")
        << QStringLiteral("/media/sdcard");
    for (const QString &mr : mediaRoots) {
        QDir d(mr);
        if (!d.exists())
            continue;
        if (mr != QLatin1String("/run/media"))
            roots << mr;
        const QFileInfoList subs = d.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot);
        for (const QFileInfo &s : subs) {
            if (mr == QLatin1String("/run/media") && s.fileName() == QLatin1String("defaultuser")) {
                const QFileInfoList vols = QDir(s.absoluteFilePath()).entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot);
                for (const QFileInfo &v : vols)
                    roots << v.absoluteFilePath();
            } else if (mr == QLatin1String("/run/media")) {
                roots << s.absoluteFilePath();
            }
        }
    }
    roots.removeDuplicates();

    QSet<QString> seen;
    const int kMaxImages = 500;
    for (const QString &rootDir : roots) {
        if (!QDir(rootDir).exists())
            continue;
        QDirIterator it(rootDir, kImageFilters, QDir::Files | QDir::Readable,
                        QDirIterator::Subdirectories);
        while (it.hasNext() && m_images.size() < kMaxImages) {
            const QString path = QFileInfo(it.next()).canonicalFilePath();
            if (path.isEmpty() || seen.contains(path))
                continue;
            seen.insert(path);
            const QFileInfo fi(path);
            QVariantMap m;
            m.insert(QStringLiteral("path"), path);
            m.insert(QStringLiteral("url"), QUrl::fromLocalFile(path).toString());
            m.insert(QStringLiteral("fileName"), fi.fileName());
            m.insert(QStringLiteral("name"), fi.completeBaseName());
            m.insert(QStringLiteral("folder"), fi.absolutePath());
            m.insert(QStringLiteral("removable"), !path.startsWith(QDir::homePath()));
            m_images.append(m);
        }
    }
    emit imagesChanged();
}

QImage AmbiencePackager::loadOriented(const QString &path)
{
    QString local = path;
    if (local.startsWith(QLatin1String("file://")))
        local = QUrl(local).toLocalFile();
    QImageReader reader(local);
    reader.setAutoTransform(true); // honour EXIF orientation from phone cameras
    return reader.read();
}

QImage AmbiencePackager::cropSquare2048(const QImage &src)
{
    if (src.isNull())
        return QImage();
    const int side = qMin(src.width(), src.height());
    const int x = (src.width() - side) / 2;
    const int y = (src.height() - side) / 2;
    QImage square = src.copy(x, y, side, side);
    if (side != kOutputSize) {
        square = square.scaled(kOutputSize, kOutputSize,
                               Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    }
    // JPEG has no alpha channel.
    return square.convertToFormat(QImage::Format_RGB32);
}

QString AmbiencePackager::toAmbienceColor(const QColor &c, int alpha)
{
    return QStringLiteral("#%1%2%3%4")
        .arg(alpha, 2, 16, QLatin1Char('0'))
        .arg(c.red(), 2, 16, QLatin1Char('0'))
        .arg(c.green(), 2, 16, QLatin1Char('0'))
        .arg(c.blue(), 2, 16, QLatin1Char('0'))
        .toUpper();
}

QVariantMap AmbiencePackager::analyze(const QImage &image)
{
    QVariantMap r;
    if (image.isNull()) {
        r.insert(QStringLiteral("ok"), false);
        r.insert(QStringLiteral("error"), QStringLiteral("Image could not be loaded"));
        return r;
    }

    const QImage small = image.scaled(64, 64, Qt::IgnoreAspectRatio, Qt::SmoothTransformation)
                              .convertToFormat(QImage::Format_RGB32);

    double lumSum = 0.0;
    int n = 0;
    // 24 hue buckets for vibrant accent detection.
    const int kBuckets = 24;
    double bucketScore[kBuckets] = { 0 };
    double bucketR[kBuckets] = { 0 };
    double bucketG[kBuckets] = { 0 };
    double bucketB[kBuckets] = { 0 };
    double bucketW[kBuckets] = { 0 };

    for (int y = 0; y < small.height(); ++y) {
        for (int x = 0; x < small.width(); ++x) {
            const QColor c = QColor::fromRgb(small.pixel(x, y));
            lumSum += 0.2126 * c.redF() + 0.7152 * c.greenF() + 0.0722 * c.blueF();
            ++n;

            const qreal s = c.hslSaturationF();
            const qreal l = c.lightnessF();
            const int hue = c.hslHue();
            if (hue < 0 || s < 0.15)
                continue; // greys carry no accent hue
            // Prefer saturated colours with mid lightness.
            const qreal mid = 1.0 - qAbs(l - 0.5) * 1.6;
            const qreal w = s * s * qMax<qreal>(0.05, mid);
            const int b = qBound(0, hue * kBuckets / 360, kBuckets - 1);
            bucketScore[b] += w;
            bucketR[b] += c.redF() * w;
            bucketG[b] += c.greenF() * w;
            bucketB[b] += c.blueF() * w;
            bucketW[b] += w;
        }
    }

    const double luminance = n > 0 ? lumSum / n : 0.0;
    // Bright images get dark text (darkonlight); dark images get light text.
    const QString scheme = luminance > 0.55 ? QStringLiteral("darkonlight")
                                            : QStringLiteral("lightondark");

    int best = -1;
    for (int b = 0; b < kBuckets; ++b) {
        if (bucketW[b] > 0 && (best < 0 || bucketScore[b] > bucketScore[best]))
            best = b;
    }

    QColor accent;
    if (best >= 0) {
        accent = QColor::fromRgbF(bucketR[best] / bucketW[best],
                                  bucketG[best] / bucketW[best],
                                  bucketB[best] / bucketW[best]);
    } else {
        // Monochrome image: fall back to a neutral accent.
        accent = scheme == QLatin1String("darkonlight") ? QColor(0x00, 0x55, 0xAA)
                                                        : QColor(0x9F, 0xB4, 0xFF);
    }

    QColor highlight, primary, secondary, secondaryHighlight, highlightBg,
        highlightDimmer, overlayBg, glow;
    if (scheme == QLatin1String("lightondark")) {
        highlight = withLightness(accent, qBound<qreal>(0.55, accent.lightnessF(), 0.75), 0.35);
        secondaryHighlight = withLightness(highlight, highlight.lightnessF() - 0.10, 0.30);
        primary = QColor(255, 255, 255);
        secondary = QColor(255, 255, 255);
        highlightBg = withLightness(accent, 0.22, 0.30);
        highlightDimmer = withLightness(accent, 0.14, 0.30);
        overlayBg = withLightness(accent, 0.16, 0.25);
        glow = withLightness(accent, 0.34, 0.30);
    } else {
        highlight = withLightness(accent, qBound<qreal>(0.28, accent.lightnessF(), 0.42), 0.45);
        secondaryHighlight = withLightness(highlight, highlight.lightnessF() + 0.10, 0.40);
        primary = withLightness(accent, 0.16, 0.30);
        secondary = primary;
        highlightBg = withLightness(accent, 0.86, 0.20);
        highlightDimmer = withLightness(accent, 0.92, 0.15);
        overlayBg = mix(withLightness(accent, 0.94, 0.10), QColor(255, 255, 255), 0.4);
        glow = withLightness(accent, 0.78, 0.25);
    }

    r.insert(QStringLiteral("ok"), true);
    r.insert(QStringLiteral("width"), image.width());
    r.insert(QStringLiteral("height"), image.height());
    r.insert(QStringLiteral("luminance"), luminance);
    r.insert(QStringLiteral("colorScheme"), scheme);
    r.insert(QStringLiteral("highlightColor"), toAmbienceColor(highlight));
    r.insert(QStringLiteral("primaryColor"), toAmbienceColor(primary));
    r.insert(QStringLiteral("secondaryColor"),
             toAmbienceColor(secondary, scheme == QLatin1String("lightondark") ? 0xB0 : 0xB0));
    r.insert(QStringLiteral("secondaryHighlightColor"), toAmbienceColor(secondaryHighlight));
    r.insert(QStringLiteral("highlightBackgroundColor"), toAmbienceColor(highlightBg));
    r.insert(QStringLiteral("highlightDimmerColor"), toAmbienceColor(highlightDimmer));
    r.insert(QStringLiteral("overlayBackgroundColor"), toAmbienceColor(overlayBg));
    r.insert(QStringLiteral("backgroundGlowColor"), toAmbienceColor(glow));
    r.insert(QStringLiteral("error"), QString());
    return r;
}

QVariantMap AmbiencePackager::analyzeImage(const QString &imagePath)
{
    return analyze(loadOriented(imagePath));
}

QString AmbiencePackager::slugify(const QString &name) const
{
    QString s = name.normalized(QString::NormalizationForm_KD).toLower();
    // Drop combining marks left by decomposition so "é" becomes "e", not "e-".
    QString stripped;
    stripped.reserve(s.size());
    for (const QChar ch : s) {
        if (ch.category() != QChar::Mark_NonSpacing && ch.category() != QChar::Mark_SpacingCombining)
            stripped.append(ch);
    }
    s = stripped;
    s.replace(QRegularExpression(QStringLiteral("[^a-z0-9]+")), QStringLiteral("-"));
    s.replace(QRegularExpression(QStringLiteral("^-+|-+$")), QString());
    if (s.isEmpty())
        s = QStringLiteral("custom-ambience");
    return s.left(48);
}

QString AmbiencePackager::specFileContents(const QString &slug, const QString &displayName)
{
    QString safeName = displayName;
    safeName.replace(QLatin1Char('%'), QStringLiteral("%%"));
    safeName.replace(QLatin1Char('\n'), QLatin1Char(' '));
    QString spec;
    QTextStream t(&spec);
    t << "Name:       ambience-" << slug << "\n"
      << "Version:    1.0.0\n"
      << "Release:    1\n"
      << "Summary:    " << safeName << " ambience for Sailfish OS\n"
      << "License:    CC-BY-SA-4.0\n"
      << "BuildArch:  noarch\n"
      << "\n"
      << "%description\n"
      << safeName << " ambience created on-device with callback-scenes.\n"
      << "Build on any Linux host from this export directory with:\n"
      << "  rpmbuild -bb --define \"_sourcedir $PWD\" ambience-" << slug << ".spec\n"
      << "\n"
      << "%install\n"
      << "install -d %{buildroot}/usr/share/ambience/" << slug << "/images\n"
      << "install -m 644 %{_sourcedir}/" << slug << ".ambience %{buildroot}/usr/share/ambience/" << slug << "/\n"
      << "install -m 644 %{_sourcedir}/images/" << slug << ".jpg %{buildroot}/usr/share/ambience/" << slug << "/images/\n"
      << "\n"
      << "%post\n"
      << "systemctl-user restart ambienced.service || :\n"
      << "\n"
      << "%postun\n"
      << "systemctl-user restart ambienced.service || :\n"
      << "\n"
      << "%files\n"
      << "%defattr(-,root,root,-)\n"
      << "/usr/share/ambience/" << slug << "\n";
    return spec;
}

QVariantMap AmbiencePackager::createAndRegister(const QString &imagePath,
                                                const QString &displayName,
                                                const QString &colorScheme,
                                                const QString &highlightColor,
                                                bool applyNow)
{
    return buildBundle(imagePath, displayName, colorScheme, highlightColor, true, applyNow);
}

QVariantMap AmbiencePackager::exportBundle(const QString &imagePath,
                                           const QString &displayName,
                                           const QString &colorScheme,
                                           const QString &highlightColor)
{
    return buildBundle(imagePath, displayName, colorScheme, highlightColor, false, false);
}

QVariantMap AmbiencePackager::buildBundle(const QString &imagePath,
                                          const QString &displayName,
                                          const QString &colorScheme,
                                          const QString &highlightColor,
                                          bool registerWithAmbienced,
                                          bool applyNow)
{
    QVariantMap result;
    result.insert(QStringLiteral("ok"), false);
    result.insert(QStringLiteral("applied"), false);
    result.insert(QStringLiteral("registered"), false);

    const QImage src = loadOriented(imagePath);
    if (src.isNull()) {
        result.insert(QStringLiteral("error"), tr("Could not load image: %1").arg(imagePath));
        return result;
    }

    QString name = displayName.trimmed();
    if (name.isEmpty())
        name = QFileInfo(imagePath).completeBaseName();
    const QString slug = slugify(name);

    const QImage out = cropSquare2048(src);
    QVariantMap palette = analyze(out);

    QString scheme = colorScheme.trimmed().toLower();
    if (scheme != QLatin1String("lightondark") && scheme != QLatin1String("darkonlight"))
        scheme = palette.value(QStringLiteral("colorScheme")).toString();
    else if (scheme != palette.value(QStringLiteral("colorScheme")).toString()) {
        // User overrode the scheme: recompute text/overlay colours for that scheme
        // by analysing a luminance-inverted proxy is overkill; instead derive from
        // the accent with the requested scheme.
        QColor accent(QStringLiteral("#") + palette.value(QStringLiteral("highlightColor")).toString().right(6));
        const bool dark = scheme == QLatin1String("lightondark");
        palette.insert(QStringLiteral("primaryColor"),
                       dark ? QStringLiteral("#FFFFFFFF") : toAmbienceColor(withLightness(accent, 0.16, 0.30)));
        palette.insert(QStringLiteral("highlightColor"),
                       toAmbienceColor(dark ? withLightness(accent, 0.62, 0.35)
                                            : withLightness(accent, 0.36, 0.45)));
        palette.insert(QStringLiteral("overlayBackgroundColor"),
                       toAmbienceColor(dark ? withLightness(accent, 0.16, 0.25)
                                            : withLightness(accent, 0.94, 0.10)));
        palette.insert(QStringLiteral("backgroundGlowColor"),
                       toAmbienceColor(dark ? withLightness(accent, 0.34, 0.30)
                                            : withLightness(accent, 0.78, 0.25)));
        palette.insert(QStringLiteral("highlightBackgroundColor"),
                       toAmbienceColor(dark ? withLightness(accent, 0.22, 0.30)
                                            : withLightness(accent, 0.86, 0.20)));
        palette.insert(QStringLiteral("highlightDimmerColor"),
                       toAmbienceColor(dark ? withLightness(accent, 0.14, 0.30)
                                            : withLightness(accent, 0.92, 0.15)));
        palette.insert(QStringLiteral("secondaryHighlightColor"),
                       palette.value(QStringLiteral("highlightColor")));
    }

    const QString hc = highlightColor.trimmed();
    if (!hc.isEmpty()) {
        QColor c(hc.startsWith(QLatin1Char('#')) ? hc : QStringLiteral("#") + hc);
        if (hc.startsWith(QLatin1Char('#')) && hc.size() == 9) {
            // #AARRGGBB: QColor parses #AARRGGBB already, keep as-is.
            c = QColor(hc);
        }
        if (c.isValid())
            palette.insert(QStringLiteral("highlightColor"), toAmbienceColor(c));
    }

    // --- Write export bundle -------------------------------------------------
    const QString exportDir = exportRoot() + QLatin1Char('/') + slug;
    QDir dir;
    if (!dir.mkpath(exportDir + QStringLiteral("/images"))) {
        result.insert(QStringLiteral("error"), tr("Could not create %1").arg(exportDir));
        return result;
    }
    const QString jpgPath = exportDir + QStringLiteral("/images/") + slug + QStringLiteral(".jpg");
    if (!out.save(jpgPath, "JPEG", 92)) {
        result.insert(QStringLiteral("error"), tr("Could not save %1").arg(jpgPath));
        return result;
    }

    QJsonObject obj;
    obj.insert(QStringLiteral("displayName"), name);
    obj.insert(QStringLiteral("wallpaper"), slug + QStringLiteral(".jpg"));
    obj.insert(QStringLiteral("primaryColor"), palette.value(QStringLiteral("primaryColor")).toString());
    obj.insert(QStringLiteral("secondaryColor"), palette.value(QStringLiteral("secondaryColor")).toString());
    obj.insert(QStringLiteral("highlightColor"), palette.value(QStringLiteral("highlightColor")).toString());
    obj.insert(QStringLiteral("secondaryHighlightColor"), palette.value(QStringLiteral("secondaryHighlightColor")).toString());
    obj.insert(QStringLiteral("highlightBackgroundColor"), palette.value(QStringLiteral("highlightBackgroundColor")).toString());
    obj.insert(QStringLiteral("highlightDimmerColor"), palette.value(QStringLiteral("highlightDimmerColor")).toString());
    obj.insert(QStringLiteral("overlayBackgroundColor"), palette.value(QStringLiteral("overlayBackgroundColor")).toString());
    obj.insert(QStringLiteral("backgroundGlowColor"), palette.value(QStringLiteral("backgroundGlowColor")).toString());
    obj.insert(QStringLiteral("colorScheme"), scheme);
    obj.insert(QStringLiteral("favorite"), false);
    obj.insert(QStringLiteral("version"), 3);
    obj.insert(QStringLiteral("timestamp"), QDateTime::currentDateTime().toString(QStringLiteral("yyyy-MM-ddTHH:mm:ss")));
    // Ringer/notification tones are intentionally omitted so installing or
    // applying this ambience never changes the user's sound settings.

    const QString ambiencePath = exportDir + QLatin1Char('/') + slug + QStringLiteral(".ambience");
    QString error;
    if (!writeTextFile(ambiencePath, QString::fromUtf8(QJsonDocument(obj).toJson(QJsonDocument::Indented)), &error)) {
        result.insert(QStringLiteral("error"), error);
        return result;
    }

    const QString specPath = exportDir + QStringLiteral("/ambience-") + slug + QStringLiteral(".spec");
    if (!writeTextFile(specPath, specFileContents(slug, name), &error)) {
        result.insert(QStringLiteral("error"), error);
        return result;
    }

    // Keep a copy where AmbienceManager discovers user ambiences.
    const QString userDir = AmbienceManager::userAmbienceDir() + QLatin1Char('/') + slug;
    dir.mkpath(userDir + QStringLiteral("/images"));
    QFile::remove(userDir + QLatin1Char('/') + slug + QStringLiteral(".ambience"));
    QFile::remove(userDir + QStringLiteral("/images/") + slug + QStringLiteral(".jpg"));
    QFile::copy(ambiencePath, userDir + QLatin1Char('/') + slug + QStringLiteral(".ambience"));
    QFile::copy(jpgPath, userDir + QStringLiteral("/images/") + slug + QStringLiteral(".jpg"));

    const QString imageUrl = QUrl::fromLocalFile(jpgPath).toString();
    result.insert(QStringLiteral("ok"), true);
    result.insert(QStringLiteral("slug"), slug);
    result.insert(QStringLiteral("displayName"), name);
    result.insert(QStringLiteral("exportDir"), exportDir);
    result.insert(QStringLiteral("ambiencePath"), ambiencePath);
    result.insert(QStringLiteral("ambienceUrl"), QUrl::fromLocalFile(ambiencePath).toString());
    result.insert(QStringLiteral("imagePath"), jpgPath);
    result.insert(QStringLiteral("imageUrl"), imageUrl);
    result.insert(QStringLiteral("specPath"), specPath);
    result.insert(QStringLiteral("colorScheme"), scheme);
    result.insert(QStringLiteral("highlightColor"), palette.value(QStringLiteral("highlightColor")).toString());

    QString message = tr("Exported %1").arg(exportDir);

    // --- Register / apply via ambienced ---------------------------------------
    // ambienced only loads bundles installed under /usr/share/ambience (via RPM),
    // so on-device we register the processed 2048x2048 image with createAmbience,
    // which makes it immediately selectable, and then activate it if requested.
    if (registerWithAmbienced && m_manager) {
        const QVariantMap created = m_manager->createAmbience(imageUrl);
        if (created.value(QStringLiteral("ok")).toBool()) {
            result.insert(QStringLiteral("registered"), true);
            result.insert(QStringLiteral("contentId"), created.value(QStringLiteral("contentId")));
            message += tr("; registered with ambienced");
        } else {
            message += tr("; ambienced createAmbience failed: %1")
                           .arg(created.value(QStringLiteral("error")).toString());
        }
        if (applyNow) {
            const QVariantMap applied = m_manager->applyAmbience(imageUrl);
            if (applied.value(QStringLiteral("ok")).toBool()) {
                result.insert(QStringLiteral("applied"), true);
                result.insert(QStringLiteral("contentId"), applied.value(QStringLiteral("contentId")));
                message += tr("; applied");
            } else {
                result.insert(QStringLiteral("ok"), false);
                result.insert(QStringLiteral("error"),
                              tr("Bundle exported, but applying failed: %1")
                                  .arg(applied.value(QStringLiteral("error")).toString()));
            }
        }
    }

    if (m_manager)
        m_manager->refresh();

    result.insert(QStringLiteral("message"), message);
    return result;
}
