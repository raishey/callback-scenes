// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

#include "ambiencemanager.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonParseError>
#include <QProcess>
#include <QSet>
#include <QStandardPaths>
#include <QUrl>

namespace {
const char *kAmbiencedService = "com.jolla.ambienced";
const char *kAmbiencedPath = "/com/jolla/ambienced";
const char *kAmbiencedInterface = "com.jolla.ambienced";
const char *kActiveKey = "/desktop/jolla/theme/active_ambience";

QString stripDconfQuotes(QString value)
{
    value = value.trimmed();
    if (value.size() >= 2
        && ((value.startsWith(QLatin1Char('\'')) && value.endsWith(QLatin1Char('\'')))
            || (value.startsWith(QLatin1Char('"')) && value.endsWith(QLatin1Char('"'))))) {
        value = value.mid(1, value.size() - 2);
    }
    return value;
}
}

AmbienceManager::AmbienceManager(QObject *parent)
    : QObject(parent)
{
    refresh();
}

QString AmbienceManager::systemAmbienceDir()
{
    return QStringLiteral("/usr/share/ambience");
}

QString AmbienceManager::userAmbienceDir()
{
    const QString base = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
    return base + QStringLiteral("/callback-scenes/ambiences");
}

QString AmbienceManager::normalizeUrl(const QString &urlOrPath)
{
    const QString s = urlOrPath.trimmed();
    if (s.isEmpty())
        return s;
    if (s.startsWith(QLatin1String("file://")))
        return s;
    if (s.startsWith(QLatin1Char('/')))
        return QUrl::fromLocalFile(s).toString();
    // Bare slug such as "c64-basic-blue".
    return QUrl::fromLocalFile(systemAmbienceDir() + QLatin1Char('/') + s
                               + QLatin1Char('/') + s + QStringLiteral(".ambience")).toString();
}

QString AmbienceManager::readActiveAmbienceFromDconf()
{
    QProcess proc;
    proc.start(QStringLiteral("dconf"),
               QStringList() << QStringLiteral("read") << QLatin1String(kActiveKey));
    if (!proc.waitForStarted(2000) || !proc.waitForFinished(3000)) {
        proc.kill();
        proc.waitForFinished(500);
        return QString();
    }
    if (proc.exitStatus() != QProcess::NormalExit || proc.exitCode() != 0)
        return QString();
    return stripDconfQuotes(QString::fromUtf8(proc.readAllStandardOutput()));
}

QVariantMap AmbienceManager::parseAmbienceFile(const QString &filePath, const QString &source)
{
    QVariantMap entry;
    QFile f(filePath);
    if (!f.open(QIODevice::ReadOnly))
        return entry;

    QJsonParseError err;
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll(), &err);
    f.close();
    if (err.error != QJsonParseError::NoError || !doc.isObject()) {
        qWarning() << "callback-scenes: invalid ambience JSON" << filePath << err.errorString();
        return entry;
    }

    const QJsonObject obj = doc.object();
    const QFileInfo info(filePath);
    const QDir dir = info.absoluteDir();
    const QString slug = info.completeBaseName();

    QString wallpaper = obj.value(QStringLiteral("wallpaper")).toString();
    QString wallpaperPath;
    if (!wallpaper.isEmpty()) {
        if (wallpaper.startsWith(QLatin1String("file://")))
            wallpaper = QUrl(wallpaper).toLocalFile();
        if (QDir::isAbsolutePath(wallpaper)) {
            wallpaperPath = wallpaper;
        } else {
            const QStringList candidates = QStringList()
                << dir.absoluteFilePath(wallpaper)
                << dir.absoluteFilePath(QStringLiteral("images/") + wallpaper);
            for (const QString &c : candidates) {
                if (QFileInfo::exists(c)) {
                    wallpaperPath = c;
                    break;
                }
            }
            if (wallpaperPath.isEmpty())
                wallpaperPath = candidates.first();
        }
    }

    QString displayName = obj.value(QStringLiteral("displayName")).toString();
    if (displayName.isEmpty())
        displayName = slug;

    entry.insert(QStringLiteral("slug"), slug);
    entry.insert(QStringLiteral("displayName"), displayName);
    entry.insert(QStringLiteral("wallpaper"), wallpaper);
    entry.insert(QStringLiteral("wallpaperPath"), wallpaperPath);
    entry.insert(QStringLiteral("wallpaperUrl"),
                 wallpaperPath.isEmpty() ? QString() : QUrl::fromLocalFile(wallpaperPath).toString());
    // Preview URL for the scene list: only set when the wallpaper file really
    // exists, so a missing or stale wallpaper never produces a broken-image load.
    // (wallpaperUrl itself is left unchanged because it is also compared with the
    // active ambience when ambienced reports an image URL.)
    const bool wallpaperAvailable = !wallpaperPath.isEmpty() && QFileInfo(wallpaperPath).isFile();
    entry.insert(QStringLiteral("wallpaperAvailable"), wallpaperAvailable);
    entry.insert(QStringLiteral("wallpaperPreviewUrl"),
                 wallpaperAvailable ? QUrl::fromLocalFile(wallpaperPath).toString() : QString());
    entry.insert(QStringLiteral("highlightColor"),
                 obj.value(QStringLiteral("highlightColor")).toString(QStringLiteral("#FF8888FF")));
    entry.insert(QStringLiteral("primaryColor"),
                 obj.value(QStringLiteral("primaryColor")).toString(QStringLiteral("#FFFFFFFF")));
    entry.insert(QStringLiteral("colorScheme"),
                 obj.value(QStringLiteral("colorScheme")).toString(QStringLiteral("lightondark")));
    entry.insert(QStringLiteral("ambiencePath"), info.absoluteFilePath());
    entry.insert(QStringLiteral("ambienceUrl"), QUrl::fromLocalFile(info.absoluteFilePath()).toString());
    entry.insert(QStringLiteral("source"), source);
    return entry;
}

QVariantMap AmbienceManager::callAmbienced(const QString &method, const QString &url)
{
    QVariantMap result;
    result.insert(QStringLiteral("ok"), false);
    result.insert(QStringLiteral("url"), url);
    result.insert(QStringLiteral("contentId"), QVariant::fromValue<qlonglong>(-1));

    QDBusInterface iface(QLatin1String(kAmbiencedService),
                         QLatin1String(kAmbiencedPath),
                         QLatin1String(kAmbiencedInterface),
                         QDBusConnection::sessionBus());
    if (!iface.isValid()) {
        result.insert(QStringLiteral("error"),
                      QStringLiteral("com.jolla.ambienced is not available on the session bus"));
        return result;
    }
    iface.setTimeout(5000);

    const QDBusMessage reply = iface.call(method, url);
    if (reply.type() == QDBusMessage::ErrorMessage) {
        result.insert(QStringLiteral("error"),
                      reply.errorName() + QStringLiteral(": ") + reply.errorMessage());
        return result;
    }

    qlonglong contentId = -1;
    if (!reply.arguments().isEmpty()) {
        bool ok = false;
        const qlonglong v = reply.arguments().first().toLongLong(&ok);
        if (ok)
            contentId = v;
    }
    result.insert(QStringLiteral("ok"), true);
    result.insert(QStringLiteral("contentId"), QVariant::fromValue<qlonglong>(contentId));
    result.insert(QStringLiteral("error"), QString());
    return result;
}

void AmbienceManager::scanDirectory(const QString &rootDir, const QString &source)
{
    QDir root(rootDir);
    if (!root.exists())
        return;

    QSet<QString> seen;
    for (const QVariant &v : m_ambiences)
        seen.insert(v.toMap().value(QStringLiteral("ambienceUrl")).toString());

    const QFileInfoList subdirs = root.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
    for (const QFileInfo &sub : subdirs) {
        QDir d(sub.absoluteFilePath());
        QFileInfoList files = d.entryInfoList(QStringList() << (sub.fileName() + QStringLiteral(".ambience")),
                                              QDir::Files);
        if (files.isEmpty())
            files = d.entryInfoList(QStringList() << QStringLiteral("*.ambience"), QDir::Files, QDir::Name);
        if (files.isEmpty())
            continue;
        const QVariantMap entry = parseAmbienceFile(files.first().absoluteFilePath(), source);
        if (entry.isEmpty())
            continue;
        const QString url = entry.value(QStringLiteral("ambienceUrl")).toString();
        if (seen.contains(url))
            continue;
        seen.insert(url);
        m_ambiences.append(entry);
    }
}

void AmbienceManager::refresh()
{
    m_ambiences.clear();
    scanDirectory(systemAmbienceDir(), QStringLiteral("system"));
    scanDirectory(userAmbienceDir(), QStringLiteral("user"));
    emit ambiencesChanged();
    refreshActive();
    emit activeAmbienceChanged();
}

void AmbienceManager::refreshActive()
{
    const QString active = readActiveAmbienceFromDconf();
    if (active != m_active) {
        m_active = active;
        emit activeAmbienceChanged();
    }
}

QVariantList AmbienceManager::ambiences() const { return m_ambiences; }
int AmbienceManager::count() const { return m_ambiences.size(); }
QString AmbienceManager::activeAmbience() const { return m_active; }
QString AmbienceManager::lastError() const { return m_lastError; }

int AmbienceManager::indexOfUrl(const QString &url) const
{
    if (url.isEmpty())
        return -1;
    const QString want = normalizeUrl(url);
    for (int i = 0; i < m_ambiences.size(); ++i) {
        const QVariantMap m = m_ambiences.at(i).toMap();
        if (m.value(QStringLiteral("ambienceUrl")).toString() == want)
            return i;
        // Ambiences created from an image are stored by ambienced under the image URL.
        if (m.value(QStringLiteral("wallpaperUrl")).toString() == want)
            return i;
    }
    return -1;
}

QString AmbienceManager::urlForSlug(const QString &slug) const
{
    for (const QVariant &v : m_ambiences) {
        const QVariantMap m = v.toMap();
        if (m.value(QStringLiteral("slug")).toString() == slug)
            return m.value(QStringLiteral("ambienceUrl")).toString();
    }
    return QString();
}

int AmbienceManager::activeIndex() const
{
    return indexOfUrl(m_active);
}

QVariantMap AmbienceManager::ambienceAt(int index) const
{
    if (index < 0 || index >= m_ambiences.size())
        return QVariantMap();
    return m_ambiences.at(index).toMap();
}

QString AmbienceManager::activeAmbienceName() const
{
    const int idx = activeIndex();
    if (idx >= 0)
        return m_ambiences.at(idx).toMap().value(QStringLiteral("displayName")).toString();
    if (m_active.isEmpty())
        return tr("Unknown");
    QString base = QFileInfo(QUrl(m_active).toLocalFile()).completeBaseName();
    if (base.isEmpty())
        base = m_active;
    return base;
}

QString AmbienceManager::activeHighlightColor() const
{
    const int idx = activeIndex();
    if (idx >= 0)
        return m_ambiences.at(idx).toMap().value(QStringLiteral("highlightColor")).toString();
    return QStringLiteral("#FF8888FF");
}

void AmbienceManager::setLastError(const QString &error)
{
    if (error == m_lastError)
        return;
    m_lastError = error;
    emit lastErrorChanged();
}

QVariantMap AmbienceManager::applyAmbience(const QString &ambienceUrl)
{
    const QString url = normalizeUrl(ambienceUrl);
    QVariantMap result;
    if (url.isEmpty()) {
        result.insert(QStringLiteral("ok"), false);
        result.insert(QStringLiteral("error"), tr("No ambience URL given"));
        setLastError(result.value(QStringLiteral("error")).toString());
        return result;
    }

    result = callAmbienced(QStringLiteral("setAmbience"), url);
    if (result.value(QStringLiteral("ok")).toBool()) {
        setLastError(QString());
        m_active = url;
        emit activeAmbienceChanged();
        emit ambienceApplied(url, result.value(QStringLiteral("contentId")).toLongLong());
        // ambienced writes dconf asynchronously; re-read shortly after.
        refreshActive();
    } else {
        setLastError(result.value(QStringLiteral("error")).toString());
    }
    return result;
}

QVariantMap AmbienceManager::createAmbience(const QString &url)
{
    QVariantMap result = callAmbienced(QStringLiteral("createAmbience"), normalizeUrl(url));
    if (!result.value(QStringLiteral("ok")).toBool())
        setLastError(result.value(QStringLiteral("error")).toString());
    return result;
}

QVariantMap AmbienceManager::applyIndex(int index)
{
    if (index < 0 || index >= m_ambiences.size()) {
        QVariantMap r;
        r.insert(QStringLiteral("ok"), false);
        r.insert(QStringLiteral("error"), tr("Ambience index out of range"));
        return r;
    }
    return applyAmbience(m_ambiences.at(index).toMap().value(QStringLiteral("ambienceUrl")).toString());
}

QVariantMap AmbienceManager::applyNextAmbience()
{
    if (m_ambiences.isEmpty()) {
        QVariantMap r;
        r.insert(QStringLiteral("ok"), false);
        r.insert(QStringLiteral("error"), tr("No ambiences found"));
        setLastError(r.value(QStringLiteral("error")).toString());
        return r;
    }
    refreshActive();
    const int current = activeIndex();
    const int next = (current < 0) ? 0 : (current + 1) % m_ambiences.size();
    return applyIndex(next);
}
