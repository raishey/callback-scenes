// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

#include "schedulemanager.h"
#include "ambiencemanager.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileDevice>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTextStream>
#include <QTimer>
#include <QUrl>

#include <algorithm>

namespace {
const QString kUnitPrefix = QStringLiteral("callback-scenes-");

int calendarSortMinutes(const QString &onCalendar)
{
    static const QRegularExpression re(
        QStringLiteral("(?:^|\\s)(\\d{1,2}):(\\d{2})(?::\\d{2})?(?:\\s|$)"));
    const QRegularExpressionMatch m = re.match(onCalendar.trimmed());
    if (!m.hasMatch())
        return 24 * 60;
    bool okH = false, okM = false;
    const int hour = m.captured(1).toInt(&okH);
    const int minute = m.captured(2).toInt(&okM);
    if (!okH || !okM || hour < 0 || hour >= 24 || minute < 0 || minute >= 60)
        return 24 * 60;
    return hour * 60 + minute;
}

QString shellQuoteDouble(const QString &s)
{
    // Wrap in double quotes for systemd's ExecStart parsing; escape backslashes and quotes.
    QString e = s;
    e.replace(QLatin1Char('\\'), QStringLiteral("\\\\"));
    e.replace(QLatin1Char('"'), QStringLiteral("\\\""));
    return QLatin1Char('"') + e + QLatin1Char('"');
}
}

ScheduleManager::ScheduleManager(AmbienceManager *manager, QObject *parent)
    : QObject(parent)
    , m_manager(manager)
{
    load();
    // Do not run systemctl synchronously here: ScheduleManager is constructed before
    // view->show(), and blocking QProcess calls would stop the window from appearing.
    // Defer the check until after the event loop has rendered the first frame.
    if (!m_schedules.isEmpty())
        QTimer::singleShot(500, this, SLOT(syncIfNeeded()));
}

QVariantList ScheduleManager::schedules() const { return m_schedules; }
QString ScheduleManager::status() const { return m_status; }

QString ScheduleManager::configPath() const
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)
           + QStringLiteral("/callback-scenes/schedules.json");
}

QString ScheduleManager::unitDir() const
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)
           + QStringLiteral("/systemd/user");
}

void ScheduleManager::setStatus(const QString &status)
{
    m_status = status;
    emit statusChanged();
}

QString ScheduleManager::sanitizeId(const QString &id)
{
    QString s = id.toLower();
    s.replace(QRegularExpression(QStringLiteral("[^a-z0-9-]+")), QStringLiteral("-"));
    s.replace(QRegularExpression(QStringLiteral("^-+|-+$")), QString());
    return s.left(40);
}

bool ScheduleManager::isValidOnCalendar(const QString &onCalendar)
{
    // Conservative allow-list: digits, letters (weekday names, UTC), and : - * , . / space
    static const QRegularExpression re(QStringLiteral("^[A-Za-z0-9:,.*/\\-]+( [A-Za-z0-9:,.*/\\-]+)*$"));
    const QString s = onCalendar.trimmed();
    return !s.isEmpty() && s.size() <= 64 && re.match(s).hasMatch();
}

bool ScheduleManager::isSafeAmbienceUrl(const QString &url)
{
    static const QRegularExpression re(QStringLiteral("^file:///[A-Za-z0-9/_.+%~ -]+$"));
    return url.size() <= 512 && re.match(url).hasMatch() && !url.contains(QLatin1String(".."));
}

void ScheduleManager::load()
{
    m_schedules.clear();
    QFile f(configPath());
    if (f.exists() && f.open(QIODevice::ReadOnly)) {
        QJsonParseError err;
        const QJsonDocument doc = QJsonDocument::fromJson(f.readAll(), &err);
        f.close();
        if (err.error == QJsonParseError::NoError && doc.isArray()) {
            const QJsonArray arr = doc.array();
            for (const QJsonValue &v : arr) {
                if (!v.isObject())
                    continue;
                const QJsonObject o = v.toObject();
                QVariantMap m;
                m.insert(QStringLiteral("id"), sanitizeId(o.value(QStringLiteral("id")).toString()));
                m.insert(QStringLiteral("label"), o.value(QStringLiteral("label")).toString());
                m.insert(QStringLiteral("ambienceUrl"), o.value(QStringLiteral("ambienceUrl")).toString());
                m.insert(QStringLiteral("onCalendar"), o.value(QStringLiteral("onCalendar")).toString());
                m.insert(QStringLiteral("enabled"), o.value(QStringLiteral("enabled")).toBool(true));
                if (m.value(QStringLiteral("id")).toString().isEmpty())
                    continue;
                m_schedules.append(m);
            }
        } else {
            setStatus(tr("schedules.json is invalid; starting with an empty schedule"));
        }
    }
    sortSchedules();
    emit schedulesChanged();
}

void ScheduleManager::sortSchedules()
{
    std::stable_sort(m_schedules.begin(), m_schedules.end(),
                     [](const QVariant &a, const QVariant &b) {
                         const QVariantMap ma = a.toMap();
                         const QVariantMap mb = b.toMap();
                         const int ta = calendarSortMinutes(ma.value(QStringLiteral("onCalendar")).toString());
                         const int tb = calendarSortMinutes(mb.value(QStringLiteral("onCalendar")).toString());
                         if (ta != tb)
                             return ta < tb;
                         const int lc = QString::compare(ma.value(QStringLiteral("label")).toString(),
                                                         mb.value(QStringLiteral("label")).toString(),
                                                         Qt::CaseInsensitive);
                         if (lc != 0)
                             return lc < 0;
                         return ma.value(QStringLiteral("id")).toString()
                                < mb.value(QStringLiteral("id")).toString();
                     });
}

bool ScheduleManager::save()
{
    const QString path = configPath();
    QDir().mkpath(QFileInfo(path).absolutePath());
    QJsonArray arr;
    for (const QVariant &v : m_schedules)
        arr.append(QJsonObject::fromVariantMap(v.toMap()));
    QSaveFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        setStatus(tr("Could not write %1: %2").arg(path, f.errorString()));
        return false;
    }
    f.write(QJsonDocument(arr).toJson(QJsonDocument::Indented));
    if (!f.commit()) {
        setStatus(tr("Could not save %1").arg(path));
        return false;
    }
    return true;
}

int ScheduleManager::indexOfId(const QString &id) const
{
    for (int i = 0; i < m_schedules.size(); ++i) {
        if (m_schedules.at(i).toMap().value(QStringLiteral("id")).toString() == id)
            return i;
    }
    return -1;
}

QString ScheduleManager::uniqueId(const QString &base) const
{
    QString b = sanitizeId(base);
    if (b.isEmpty())
        b = QStringLiteral("rule");
    QString candidate = b;
    int n = 2;
    while (indexOfId(candidate) >= 0)
        candidate = b + QLatin1Char('-') + QString::number(n++);
    return candidate;
}

QString ScheduleManager::setRule(const QString &id, const QString &label,
                                 const QString &ambienceUrl, const QString &onCalendar,
                                 bool enabled)
{
    const QString url = AmbienceManager::normalizeUrl(ambienceUrl);
    if (!isSafeAmbienceUrl(url)) {
        setStatus(tr("Invalid ambience URL"));
        return QString();
    }
    if (!isValidOnCalendar(onCalendar)) {
        setStatus(tr("Invalid calendar expression: %1").arg(onCalendar));
        return QString();
    }

    QVariantMap m;
    QString rid = sanitizeId(id);
    const int idx = rid.isEmpty() ? -1 : indexOfId(rid);
    if (idx < 0 && rid.isEmpty())
        rid = uniqueId(label.isEmpty() ? QStringLiteral("rule") : label);
    m.insert(QStringLiteral("id"), rid);
    m.insert(QStringLiteral("label"), label);
    m.insert(QStringLiteral("ambienceUrl"), url);
    m.insert(QStringLiteral("onCalendar"), onCalendar.trimmed());
    m.insert(QStringLiteral("enabled"), enabled);

    if (idx >= 0)
        m_schedules[idx] = m;
    else
        m_schedules.append(m);
    sortSchedules();
    save();
    emit schedulesChanged();
    return rid;
}

bool ScheduleManager::removeRule(const QString &id)
{
    const int idx = indexOfId(sanitizeId(id));
    if (idx < 0)
        return false;
    m_schedules.removeAt(idx);
    save();
    emit schedulesChanged();
    return true;
}

bool ScheduleManager::setEnabled(const QString &id, bool enabled)
{
    const int idx = indexOfId(sanitizeId(id));
    if (idx < 0)
        return false;
    QVariantMap m = m_schedules.at(idx).toMap();
    m.insert(QStringLiteral("enabled"), enabled);
    m_schedules[idx] = m;
    save();
    emit schedulesChanged();
    return true;
}

bool ScheduleManager::toggleEnabled(int index)
{
    if (index < 0 || index >= m_schedules.size())
        return false;
    const QVariantMap m = m_schedules.at(index).toMap();
    return setEnabled(m.value(QStringLiteral("id")).toString(),
                      !m.value(QStringLiteral("enabled")).toBool());
}

bool ScheduleManager::loadCommodorePreset()
{
    struct Preset { const char *id; const char *label; const char *slug; const char *cal; };
    const Preset presets[] = {
        { "commodore-day",     "Commodore Day (VIC-20 Cyan Classic)",   "vic20-cyan-classic", "*-*-* 08:00:00" },
        { "commodore-evening", "Commodore Evening (C64 BASIC Blue)",    "c64-basic-blue",     "*-*-* 17:00:00" },
        { "commodore-night",   "Commodore Night (PET Green Phosphor)",  "pet-green-phosphor", "*-*-* 22:00:00" },
    };

    // Drop previous preset entries, keep user-defined rules.
    QVariantList kept;
    for (const QVariant &v : m_schedules) {
        if (!v.toMap().value(QStringLiteral("id")).toString().startsWith(QLatin1String("commodore-")))
            kept.append(v);
    }
    m_schedules = kept;

    QStringList missing;
    for (const Preset &p : presets) {
        const QString slug = QLatin1String(p.slug);
        QString url = m_manager ? m_manager->urlForSlug(slug) : QString();
        if (url.isEmpty()) {
            missing << slug;
            url = QUrl::fromLocalFile(AmbienceManager::systemAmbienceDir() + QLatin1Char('/')
                                      + slug + QLatin1Char('/') + slug + QStringLiteral(".ambience")).toString();
        }
        QVariantMap m;
        m.insert(QStringLiteral("id"), QLatin1String(p.id));
        m.insert(QStringLiteral("label"), QLatin1String(p.label));
        m.insert(QStringLiteral("ambienceUrl"), url);
        m.insert(QStringLiteral("onCalendar"), QLatin1String(p.cal));
        m.insert(QStringLiteral("enabled"), true);
        m_schedules.append(m);
    }
    sortSchedules();
    const bool ok = save();
    emit schedulesChanged();
    if (!missing.isEmpty()) {
        setStatus(tr("Commodore preset loaded, but these ambiences are not installed yet: %1. "
                     "Install the Commodore Classics ambience pack first.").arg(missing.join(QStringLiteral(", "))));
    } else {
        setStatus(tr("Commodore Classics Day/Evening/Night preset loaded. Press Sync Timers to activate."));
    }
    return ok;
}

bool ScheduleManager::runSystemctl(const QStringList &args, QString *output)
{
    QProcess p;
    p.start(QStringLiteral("systemctl"), QStringList() << QStringLiteral("--user") << args);
    if (!p.waitForStarted(3000) || !p.waitForFinished(10000)) {
        p.kill();
        p.waitForFinished(500);
        if (output)
            *output = QStringLiteral("systemctl did not finish");
        return false;
    }
    if (output)
        *output = QString::fromUtf8(p.readAllStandardOutput() + p.readAllStandardError()).trimmed();
    return p.exitStatus() == QProcess::NormalExit && p.exitCode() == 0;
}

bool ScheduleManager::buildUnitContents(const QVariantMap &rule, QString *serviceOut, QString *timerOut, QString *error) const
{
    const QString id = rule.value(QStringLiteral("id")).toString();
    const QString url = rule.value(QStringLiteral("ambienceUrl")).toString();
    const QString cal = rule.value(QStringLiteral("onCalendar")).toString();
    QString label = rule.value(QStringLiteral("label")).toString();
    label.replace(QLatin1Char('\n'), QLatin1Char(' '));

    if (!isSafeAmbienceUrl(url)) {
        if (error) *error = QStringLiteral("unsafe ambience URL in rule ") + id;
        return false;
    }
    if (!isValidOnCalendar(cal)) {
        if (error) *error = QStringLiteral("invalid OnCalendar in rule ") + id;
        return false;
    }

    // Idempotent switch: only call setAmbience when the target is not already active.
    // dconf prints string values wrapped in single quotes, so compare against the quoted URL.
    // '$' is written as '$$' because systemd expands '$' specifiers in ExecStart.
    QString safeUrl = url;
    safeUrl.replace(QLatin1Char('%'), QStringLiteral("%%"));
    const QString finalCommand = QStringLiteral(
        "cur=$$(dconf read /desktop/jolla/theme/active_ambience 2>/dev/null); "
        "target=\"%1\"; "
        "[ \"$$cur\" = \"$$target\" ] && exit 0; "
        "exec dbus-send --session --type=method_call --print-reply --dest=com.jolla.ambienced /com/jolla/ambienced "
        "com.jolla.ambienced.setAmbience \"string:%2\"")
        .arg(QLatin1Char('\'') + safeUrl + QLatin1Char('\''), safeUrl);

    QString service;
    QTextStream s(&service);
    s << "# Generated by callback-scenes. Manual edits will be overwritten.\n"
      << "[Unit]\n"
      << "Description=Callback ambience schedule: " << (label.isEmpty() ? id : label) << "\n"
      << "\n"
      << "[Service]\n"
      << "Type=oneshot\n"
      << "ExecStart=/bin/sh -c " << shellQuoteDouble(finalCommand) << "\n";

    QString timer;
    QTextStream t(&timer);
    t << "# Generated by callback-scenes. Manual edits will be overwritten.\n"
      << "[Unit]\n"
      << "Description=Callback ambience timer: " << (label.isEmpty() ? id : label) << "\n"
      << "\n"
      << "[Timer]\n"
      << "OnCalendar=" << cal.trimmed() << "\n"
      << "Persistent=true\n"
      << "AccuracySec=30s\n"
      << "\n"
      << "[Install]\n"
      << "WantedBy=timers.target\n";

    if (serviceOut)
        *serviceOut = service;
    if (timerOut)
        *timerOut = timer;
    return true;
}

bool ScheduleManager::writeUnitFiles(const QVariantMap &rule, QString *error) const
{
    const QString id = rule.value(QStringLiteral("id")).toString();
    QString service, timer;
    if (!buildUnitContents(rule, &service, &timer, error))
        return false;

    const QString base = unitDir() + QLatin1Char('/') + kUnitPrefix + id;
    const QList<QPair<QString, QString> > files = QList<QPair<QString, QString> >()
        << qMakePair(base + QStringLiteral(".service"), service)
        << qMakePair(base + QStringLiteral(".timer"), timer);
    for (const QPair<QString, QString> &f : files) {
        QSaveFile out(f.first);
        if (!out.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
            if (error) *error = QStringLiteral("cannot write ") + f.first;
            return false;
        }
        out.write(f.second.toUtf8());
        if (!out.commit()) {
            if (error) *error = QStringLiteral("cannot save ") + f.first;
            return false;
        }
        QFile::setPermissions(f.first,
                              QFileDevice::ReadOwner | QFileDevice::WriteOwner
                              | QFileDevice::ReadGroup | QFileDevice::ReadOther);
    }
    return true;
}

namespace {
bool fileMatches(const QString &path, const QString &expected)
{
    QFile f(path);
    if (!f.exists() || !f.open(QIODevice::ReadOnly))
        return false;
    const QByteArray data = f.readAll();
    f.close();
    if (data != expected.toUtf8())
        return false;
    return (QFile::permissions(path) & QFileDevice::WriteOther) == 0;
}
}

bool ScheduleManager::unitsUpToDate() const
{
    const QDir d(unitDir());
    QStringList keep;
    for (const QVariant &v : m_schedules) {
        const QVariantMap rule = v.toMap();
        const QString id = rule.value(QStringLiteral("id")).toString();
        QString service, timer;
        if (!buildUnitContents(rule, &service, &timer, nullptr))
            return false;
        const QString base = d.filePath(kUnitPrefix + id);
        if (!fileMatches(base + QStringLiteral(".service"), service)
            || !fileMatches(base + QStringLiteral(".timer"), timer))
            return false;
        keep << id;
    }
    // Stale units from removed rules also need a sync.
    const QFileInfoList files = d.entryInfoList(QStringList() << (kUnitPrefix + QStringLiteral("*.timer"))
                                                              << (kUnitPrefix + QStringLiteral("*.service")),
                                                QDir::Files);
    for (const QFileInfo &fi : files) {
        if (!keep.contains(fi.completeBaseName().mid(kUnitPrefix.size())))
            return false;
    }
    return true;
}

void ScheduleManager::syncIfNeeded()
{
    if (m_schedules.isEmpty() || unitsUpToDate())
        return;
    syncSystemdTimers();
}

void ScheduleManager::removeStaleUnits(const QStringList &keepIds) const
{
    QDir d(unitDir());
    const QFileInfoList files = d.entryInfoList(QStringList() << (kUnitPrefix + QStringLiteral("*.timer"))
                                                              << (kUnitPrefix + QStringLiteral("*.service")),
                                                QDir::Files);
    for (const QFileInfo &fi : files) {
        QString id = fi.completeBaseName().mid(kUnitPrefix.size());
        if (keepIds.contains(id))
            continue;
        if (fi.suffix() == QLatin1String("timer"))
            runSystemctl(QStringList() << QStringLiteral("disable") << QStringLiteral("--now") << fi.fileName());
        QFile::remove(fi.absoluteFilePath());
    }
}

bool ScheduleManager::syncSystemdTimers()
{
    if (!QDir().mkpath(unitDir())) {
        setStatus(tr("Cannot create %1").arg(unitDir()));
        return false;
    }

    QStringList keep;
    QStringList problems;
    for (const QVariant &v : m_schedules) {
        const QVariantMap rule = v.toMap();
        QString err;
        if (writeUnitFiles(rule, &err))
            keep << rule.value(QStringLiteral("id")).toString();
        else
            problems << err;
    }
    removeStaleUnits(keep);

    QString out;
    if (!runSystemctl(QStringList() << QStringLiteral("daemon-reload"), &out)) {
        setStatus(tr("systemctl --user daemon-reload failed: %1").arg(out));
        return false;
    }

    int enabled = 0, disabled = 0;
    for (const QVariant &v : m_schedules) {
        const QVariantMap rule = v.toMap();
        const QString id = rule.value(QStringLiteral("id")).toString();
        if (!keep.contains(id))
            continue;
        const QString unit = kUnitPrefix + id + QStringLiteral(".timer");
        const bool on = rule.value(QStringLiteral("enabled")).toBool();
        const bool ok = on
            ? runSystemctl(QStringList() << QStringLiteral("enable") << QStringLiteral("--now") << unit, &out)
            : runSystemctl(QStringList() << QStringLiteral("disable") << QStringLiteral("--now") << unit, &out);
        if (!ok)
            problems << (unit + QStringLiteral(": ") + out);
        else if (on)
            ++enabled;
        else
            ++disabled;
    }

    QString msg = tr("Timers synced: %1 enabled, %2 disabled.").arg(enabled).arg(disabled);
    if (!problems.isEmpty())
        msg += QLatin1Char(' ') + tr("Problems: %1").arg(problems.join(QStringLiteral("; ")));
    setStatus(msg);
    return problems.isEmpty();
}

QString ScheduleManager::timerStatus()
{
    QString out;
    runSystemctl(QStringList() << QStringLiteral("list-timers") << QStringLiteral("--all")
                               << QStringLiteral("--no-pager")
                               << (kUnitPrefix + QStringLiteral("*")), &out);
    return out;
}
