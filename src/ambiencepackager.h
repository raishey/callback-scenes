// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

#ifndef AMBIENCEPACKAGER_H
#define AMBIENCEPACKAGER_H

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QImage>
#include <QColor>

class AmbienceManager;

/*!
 * Creates Sailfish ambiences from pictures stored on the device:
 * lists candidate images, analyses colours, crops/scales to 2048x2048,
 * writes a .ambience bundle plus a ready-to-build noarch RPM spec, and
 * registers/applies the result through com.jolla.ambienced.
 *
 * Exposed to QML as the context property "ambiencePackager".
 */
class AmbiencePackager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList images READ images NOTIFY imagesChanged)
    Q_PROPERTY(QString exportRoot READ exportRoot CONSTANT)

public:
    static const int kOutputSize = 2048;

    explicit AmbiencePackager(AmbienceManager *manager, QObject *parent = nullptr);

    QVariantList images() const;
    QString exportRoot() const;

    //! Rescan ~/Pictures and removable media (/run/media/defaultuser, /media/sdcard ...).
    Q_INVOKABLE void refreshImages();

    /*!
     * Analyse an image. Returns:
     * { ok, width, height, luminance, colorScheme, highlightColor, primaryColor,
     *   secondaryColor, secondaryHighlightColor, highlightBackgroundColor,
     *   highlightDimmerColor, overlayBackgroundColor, backgroundGlowColor, error }
     */
    Q_INVOKABLE QVariantMap analyzeImage(const QString &imagePath);

    /*!
     * Build the ambience bundle and (optionally) apply it.
     * a colorScheme may be "lightondark", "darkonlight" or empty/"auto".
     * a highlightColor may be "#AARRGGBB", "#RRGGBB" or empty to use the extracted accent.
     * Returns { ok, slug, exportDir, ambiencePath, ambienceUrl, imagePath, imageUrl,
     *           specPath, contentId, applied, registered, message, error }.
     */
    Q_INVOKABLE QVariantMap createAndRegister(const QString &imagePath,
                                              const QString &displayName,
                                              const QString &colorScheme,
                                              const QString &highlightColor,
                                              bool applyNow);

    //! Same as createAndRegister(..., false) but never touches ambienced (pure export).
    Q_INVOKABLE QVariantMap exportBundle(const QString &imagePath,
                                         const QString &displayName,
                                         const QString &colorScheme,
                                         const QString &highlightColor);

    //! Filesystem-safe slug derived from a display name.
    Q_INVOKABLE QString slugify(const QString &name) const;

    // Pure helpers, unit-testable without D-Bus.
    static QImage loadOriented(const QString &path);
    static QImage cropSquare2048(const QImage &src);
    static QVariantMap analyze(const QImage &image);
    static QString toAmbienceColor(const QColor &c, int alpha = 255);
    static QString specFileContents(const QString &slug, const QString &displayName);

signals:
    void imagesChanged();

private:
    QVariantMap buildBundle(const QString &imagePath,
                            const QString &displayName,
                            const QString &colorScheme,
                            const QString &highlightColor,
                            bool registerWithAmbienced,
                            bool applyNow);

    AmbienceManager *m_manager;
    QVariantList m_images;
};

#endif // AMBIENCEPACKAGER_H
