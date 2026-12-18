#include <QQmlExtensionPlugin>
#include <qqml.h>
#include <QObject>
#include <QPointer>
#include <QTimer>
#include <QUrl>
#include <QMetaObject>
#include <QAtomicInt>
#include <sensormanagerinterface.h>
#include <stepcountersensor_i.h>
#include <hrmsensor_i.h>
#include <curl/curl.h>
#include <fstream>
#include <sstream>
#include <string>
#include <thread>

class WatchSensors : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int steps READ steps NOTIFY stepsChanged)
    Q_PROPERTY(int lastBpm READ lastBpm NOTIFY lastBpmChanged)

public:
    explicit WatchSensors(QObject *parent = nullptr) : QObject(parent) {
        curl_global_init(CURL_GLOBAL_DEFAULT);
        // Defer D-Bus sensorfd initialization so watchface switchover renders instantly!
        QTimer::singleShot(350, this, &WatchSensors::initSensors);
    }

    ~WatchSensors() override {
        if (m_stepIface) {
            m_stepIface->stop();
            delete m_stepIface;
        }
        if (m_hrmIface) {
            delete m_hrmIface;
        }
    }

    int steps() const { return m_steps; }
    int lastBpm() const { return m_lastBpm; }

    Q_INVOKABLE void refresh() {
        if (m_stepIface && m_stepIface->isValid()) {
            int s = static_cast<int>(m_stepIface->steps().UnsignedData().value_);
            if (s != m_steps) {
                m_steps = s;
                emit stepsChanged();
            }
        }
        if (m_hrmIface && m_hrmIface->isValid()) {
            int b = m_hrmIface->heartRate().bpm();
            if (b > 0 && b != m_lastBpm) {
                m_lastBpm = b;
                emit lastBpmChanged();
            }
        }
    }

    // Non-blocking libcurl GET with instant route check + automatic BLE Bridge proxy fallback.
    // Avoids QML XMLHttpRequest / Qt Bearer which can freeze asteroid-launcher when Wi-Fi is off!
    Q_INVOKABLE int httpGet(const QString &url) {
        const int reqId = ++m_nextReqId;
        const std::string targetUrl = url.toUtf8().toStdString();
        const QByteArray encoded = QUrl::toPercentEncoding(url);
        const std::string proxyUrl = "http://127.0.0.1:8765/proxy?url=" + encoded.toStdString();

        QPointer<WatchSensors> self(this);
        std::thread([self, reqId, targetUrl, proxyUrl]() {
            long code = 0;
            std::string body;
            CURLcode rc = CURLE_COULDNT_CONNECT;

            if (hasDefaultRoute()) {
                rc = performGet(targetUrl, 3L, 8L, code, body);
                if (rc == CURLE_OK && code >= 200 && code < 300) {
                    deliverHttp(self, reqId, true, QString::fromUtf8(body.data(), static_cast<int>(body.size())));
                    return;
                }
            }

            if (rc != CURLE_OK || code == 0) {
                long pCode = 0;
                std::string pBody;
                CURLcode pRc = performGet(proxyUrl, 2L, 20L, pCode, pBody);
                if (pRc == CURLE_OK && pCode >= 200 && pCode < 300) {
                    deliverHttp(self, reqId, true, QString::fromUtf8(pBody.data(), static_cast<int>(pBody.size())));
                    return;
                }
            }

            deliverHttp(self, reqId, false, QString());
        }).detach();

        return reqId;
    }

signals:
    void stepsChanged();
    void lastBpmChanged();
    void httpFinished(int reqId, bool ok, const QString &body);

private slots:
    void initSensors() {
        SensorManagerInterface &mgr = SensorManagerInterface::instance();
        if (mgr.isValid()) {
            mgr.loadPlugin("stepcountersensor");
            mgr.registerSensorInterface<StepCounterSensorChannelInterface>("stepcountersensor");
            m_stepIface = StepCounterSensorChannelInterface::interface("stepcountersensor");
            if (m_stepIface && m_stepIface->isValid()) {
                connect(m_stepIface, &StepCounterSensorChannelInterface::StepCounterChanged,
                        this, &WatchSensors::onStepsChanged);
                m_stepIface->start();
            }

            mgr.loadPlugin("hrmsensor");
            mgr.registerSensorInterface<HrmSensorChannelInterface>("hrmsensor");
            m_hrmIface = HrmSensorChannelInterface::interface("hrmsensor");
            if (m_hrmIface && m_hrmIface->isValid()) {
                connect(m_hrmIface, &HrmSensorChannelInterface::HeartRateChanged,
                        this, &WatchSensors::onHrmChanged);
            }
            refresh();
        }
    }

    void onStepsChanged(const Unsigned &val) {
        int s = static_cast<int>(val.UnsignedData().value_);
        if (s != m_steps) {
            m_steps = s;
            emit stepsChanged();
        }
    }

    void onHrmChanged(const HeartRate &val) {
        int b = val.bpm();
        if (b > 0 && b != m_lastBpm) {
            m_lastBpm = b;
            emit lastBpmChanged();
        }
    }

private:
    static bool hasDefaultRoute() {
        std::ifstream f("/proc/net/route");
        std::string line;
        if (!std::getline(f, line)) return false;
        while (std::getline(f, line)) {
            std::istringstream iss(line);
            std::string iface, dest, gw;
            unsigned int flags = 0;
            if (iss >> iface >> dest >> gw >> std::hex >> flags) {
                if (dest == "00000000" && (flags & 0x3) == 0x3) return true;
            }
        }
        return false;
    }

    static size_t writeCb(void *contents, size_t size, size_t nmemb, void *userp) {
        const size_t total = size * nmemb;
        auto *out = static_cast<std::string *>(userp);
        out->append(static_cast<const char *>(contents), total);
        return total;
    }

    static CURLcode performGet(const std::string &url, long connectTimeout, long totalTimeout, long &httpCode, std::string &body) {
        httpCode = 0;
        body.clear();
        CURL *curl = curl_easy_init();
        if (!curl) return CURLE_FAILED_INIT;
        curl_easy_setopt(curl, CURLOPT_URL, url.c_str());
        curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, writeCb);
        curl_easy_setopt(curl, CURLOPT_WRITEDATA, &body);
        curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 1L);
        curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L);
        curl_easy_setopt(curl, CURLOPT_CONNECTTIMEOUT, connectTimeout);
        curl_easy_setopt(curl, CURLOPT_TIMEOUT, totalTimeout);
        curl_easy_setopt(curl, CURLOPT_USERAGENT, "AsteroidOS-PipBoy/1.0");
        CURLcode rc = curl_easy_perform(curl);
        if (rc == CURLE_OK) {
            curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &httpCode);
        }
        curl_easy_cleanup(curl);
        return rc;
    }

    static void deliverHttp(QPointer<WatchSensors> self, int reqId, bool ok, const QString &body) {
        if (!self) return;
        QMetaObject::invokeMethod(self.data(), [self, reqId, ok, body]() {
            if (self) emit self->httpFinished(reqId, ok, body);
        }, Qt::QueuedConnection);
    }

    StepCounterSensorChannelInterface *m_stepIface = nullptr;
    HrmSensorChannelInterface *m_hrmIface = nullptr;
    int m_steps = 0;
    int m_lastBpm = 0;
    QAtomicInt m_nextReqId{0};
};

class PipboySensorsPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override {
        qmlRegisterType<WatchSensors>(uri, 1, 0, "WatchSensors");
    }
};

#include "plugin.moc"
