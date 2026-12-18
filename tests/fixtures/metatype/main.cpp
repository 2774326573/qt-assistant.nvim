#include <QCoreApplication>
#include <QMetaType>
#include <QObject>
#include <QThread>
#include <QTimer>
#include <atomic>

struct Probe { int shot; };
Q_DECLARE_METATYPE(Probe)

class Capture : public QObject {
    Q_OBJECT
signals:
    void finished(Probe result);
};

class Monitor : public QObject {
    Q_OBJECT
public:
    std::atomic<int> received{0};
public slots:
    void receive(Probe result) { received = result.shot; }
};

int main(int argc, char **argv) {
    QCoreApplication app(argc, argv);
    const bool registered = app.arguments().contains("--registered");
    if (registered)
        qRegisterMetaType<Probe>("Probe");
    Capture capture;
    QThread thread;
    auto *monitor = new Monitor;
    monitor->moveToThread(&thread);
    QObject::connect(&thread, &QThread::finished, monitor, &QObject::deleteLater);
    // Old-style syntax exercises the exact runtime name lookup used by Qt.
    QObject::connect(&capture, SIGNAL(finished(Probe)), monitor, SLOT(receive(Probe)));
    thread.start();
    QTimer::singleShot(0, [&] {
        emit capture.finished(Probe{42});
        emit capture.finished(Probe{42});
        QMetaObject::invokeMethod(monitor, [&] {
            QMetaObject::invokeMethod(&app, [&] {
                app.exit(monitor->received == (registered ? 42 : 0) ? 0 : 1);
            }, Qt::QueuedConnection);
        }, Qt::QueuedConnection);
    });
    QTimer::singleShot(2000, &app, [&] { app.exit(2); });
    const int code = app.exec();
    thread.quit();
    thread.wait();
    return code;
}

#include "main.moc"
