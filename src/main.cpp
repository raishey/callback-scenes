// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

#include <sailfishapp.h>

#include <QGuiApplication>
#include <QQuickView>
#include <QQmlContext>
#include <QScopedPointer>

#include "ambiencemanager.h"
#include "ambiencepackager.h"
#include "schedulemanager.h"

int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
    app->setApplicationName(QStringLiteral("callback-scenes"));
    app->setOrganizationName(QStringLiteral("org.callback"));

    AmbienceManager ambienceManager;
    AmbiencePackager ambiencePackager(&ambienceManager);
    ScheduleManager scheduleManager(&ambienceManager);

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    QQmlContext *ctx = view->rootContext();
    ctx->setContextProperty(QStringLiteral("ambienceManager"), &ambienceManager);
    ctx->setContextProperty(QStringLiteral("ambiencePackager"), &ambiencePackager);
    ctx->setContextProperty(QStringLiteral("scheduleManager"), &scheduleManager);

    view->setSource(SailfishApp::pathToMainQml());
    view->show();

    return app->exec();
}
