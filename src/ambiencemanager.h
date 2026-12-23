// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

#ifndef AMBIENCEMANAGER_H
#define AMBIENCEMANAGER_H

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

/*!
 * Discovers installed Sailfish ambiences, tracks the active ambience and
 * switches ambiences through the session D-Bus service com.jolla.ambienced.
 *
 * Exposed to QML as the context property "ambienceManager".
 */
class AmbienceManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList ambiences READ ambiences NOTIFY ambiencesChanged)
    Q_PROPERTY(int count READ count NOTIFY ambiencesChanged)
    Q_PROPERTY(QString activeAmbience READ activeAmbience NOTIFY activeAmbienceChanged)
    Q_PROPERTY(QString activeAmbienceName READ activeAmbienceName NOTIFY activeAmbienceChanged)
    Q_PROPERTY(QString activeHighlightColor READ activeHighlightColor NOTIFY activeAmbienceChanged)
    Q_PROPERTY(int activeIndex READ activeIndex NOTIFY activeAmbienceChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)

public:
    explicit AmbienceManager(QObject *parent = nullptr);

    QVariantList ambiences() const;
    int count() const;
    QString activeAmbience() const;
    QString activeAmbienceName() const;
    QString activeHighlightColor() const;
    int activeIndex() const;
    QString lastError() const;

    //! Re-scan /usr/share/ambience and the app's user ambience folder.
    Q_INVOKABLE void refresh();
    //! Re-read the active ambience from dconf.
    Q_INVOKABLE void refreshActive();

    /*!
     * Activate an ambience. a ambienceUrl may be a "file:///.../<name>.ambience"
     * bundle URL, a plain path, or a "file:///...jpg" image URL.
     * Returns a map: { ok: bool, contentId: qlonglong, url: QString, error: QString }.
     */
    Q_INVOKABLE QVariantMap applyAmbience(const QString &ambienceUrl);

    //! Switch to the ambience after the currently active one (wraps around).
    Q_INVOKABLE QVariantMap applyNextAmbience();

    //! Activate the ambience at a index in the discovered list.
    Q_INVOKABLE QVariantMap applyIndex(int index);

    //! Ask ambienced to register/create an ambience from an image or bundle URL.
    Q_INVOKABLE QVariantMap createAmbience(const QString &url);

    //! Look up a discovered ambience by index (empty map if out of range).
    Q_INVOKABLE QVariantMap ambienceAt(int index) const;

    //! Index of the discovered ambience whose URL matches a url, or -1.
    Q_INVOKABLE int indexOfUrl(const QString &url) const;

    //! Installed bundle URL for a Commodore/other pack slug, if discovered.
    Q_INVOKABLE QString urlForSlug(const QString &slug) const;

    // --- Shared helpers (also used by the packager and scheduler) ---
    static QString normalizeUrl(const QString &urlOrPath);
    static QString systemAmbienceDir();
    static QString userAmbienceDir();
    static QString readActiveAmbienceFromDconf();
    static QVariantMap parseAmbienceFile(const QString &filePath, const QString &source);
    static QVariantMap callAmbienced(const QString &method, const QString &url);

signals:
    void ambiencesChanged();
    void activeAmbienceChanged();
    void lastErrorChanged();
    void ambienceApplied(const QString &url, qlonglong contentId);

private:
    void setLastError(const QString &error);
    void scanDirectory(const QString &rootDir, const QString &source);

    QVariantList m_ambiences;
    QString m_active;
    QString m_lastError;
};

#endif // AMBIENCEMANAGER_H
