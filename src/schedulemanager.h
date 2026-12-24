// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

#ifndef SCHEDULEMANAGER_H
#define SCHEDULEMANAGER_H

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

class AmbienceManager;

/*!
 * Persists ambience schedules in ~/.config/callback-scenes/schedules.json
 * and mirrors them to systemd user timers in ~/.config/systemd/user/.
 *
 * Exposed to QML as the context property "scheduleManager".
 */
class ScheduleManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList schedules READ schedules NOTIFY schedulesChanged)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(QString configPath READ configPath CONSTANT)
    Q_PROPERTY(QString unitDir READ unitDir CONSTANT)

public:
    explicit ScheduleManager(AmbienceManager *manager, QObject *parent = nullptr);

    QVariantList schedules() const;
    QString status() const;
    QString configPath() const;
    QString unitDir() const;

    Q_INVOKABLE void load();
    Q_INVOKABLE bool save();

    //! Add or update a rule. Empty a id creates a new rule. Returns the rule id or "".
    Q_INVOKABLE QString setRule(const QString &id, const QString &label,
                                const QString &ambienceUrl, const QString &onCalendar,
                                bool enabled);
    Q_INVOKABLE bool removeRule(const QString &id);
    Q_INVOKABLE bool setEnabled(const QString &id, bool enabled);
    Q_INVOKABLE bool toggleEnabled(int index);
    Q_INVOKABLE int indexOfId(const QString &id) const;

    //! Replace the schedule with the Commodore Classics Day/Evening/Night preset.
    Q_INVOKABLE bool loadCommodorePreset();

    //! Write/refresh systemd user units and enable/disable timers to match the rules.
    Q_INVOKABLE bool syncSystemdTimers();

    //! Human readable list of active callback-scenes timers.
    Q_INVOKABLE QString timerStatus();

    static bool isValidOnCalendar(const QString &onCalendar);
    static bool isSafeAmbienceUrl(const QString &url);
    static QString sanitizeId(const QString &id);

signals:
    void schedulesChanged();
    void statusChanged();

private slots:
    //! Deferred startup sync (runs after the window is shown): rewrites units only if needed.
    void syncIfNeeded();

private:
    void setStatus(const QString &status);
    void sortSchedules();
    QString uniqueId(const QString &base) const;
    bool writeUnitFiles(const QVariantMap &rule, QString *error) const;
    bool buildUnitContents(const QVariantMap &rule, QString *serviceOut, QString *timerOut, QString *error) const;
    //! True when every rule's unit files exist on disk with current contents and are not world-writable.
    bool unitsUpToDate() const;
    void removeStaleUnits(const QStringList &keepIds) const;
    static bool runSystemctl(const QStringList &args, QString *output = nullptr);

    AmbienceManager *m_manager;
    QVariantList m_schedules;
    QString m_status;
};

#endif // SCHEDULEMANAGER_H
