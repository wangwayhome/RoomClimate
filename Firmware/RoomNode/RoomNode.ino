#include <Arduino.h>
#include <Wire.h>
#include <WiFi.h>
#include <ESPmDNS.h>
#include "Sensor.h"

#if __has_include("Secrets.h")
#include "Secrets.h"
#else
// Without local credentials the sketch only prints sensor readings over USB.
constexpr char WIFI_SSID[] = "";
constexpr char WIFI_PASSWORD[] = "";
#endif

constexpr uint8_t kAddress = 0x44;
constexpr uint16_t kPort = 47821;
NetworkServer server(kPort);
char host[28];
bool serving = false;
bool advertised = false;
bool valid = false;
uint32_t measuredAt = 0;
uint32_t retryAt = 0;
climate::Sample sample{};

bool measure() {
  Wire.beginTransmission(kAddress);
  Wire.write(0xFD);  // High precision, heater off.
  if (Wire.endTransmission() != 0) return false;
  delay(10);
  uint8_t bytes[6];
  if (Wire.requestFrom(kAddress, sizeof(bytes)) != sizeof(bytes)) return false;
  for (auto &b : bytes) b = Wire.read();
  return climate::decode(bytes, sample);
}

void setup() {
  Serial.begin(115200);
  Wire.begin(5, 6, 100000);
  if (WIFI_SSID[0]) {
    snprintf(host, sizeof(host), "room-%06lx",
             (unsigned long)(ESP.getEfuseMac() >> 24) & 0xFFFFFFUL);
    WiFi.mode(WIFI_STA);
    WiFi.setAutoReconnect(true);
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  }
}

void loop() {
  delay(5);
  const uint32_t now = millis();
  if (now - measuredAt >= 2000) {
    measuredAt = now;
    valid = measure();
    if (valid) Serial.printf("%.2f C  %.2f %%RH\n", sample.celsius, sample.humidity);
    else Serial.println("SHT40 read or CRC error");
  }
  if (!WIFI_SSID[0]) return;
  if (WiFi.status() != WL_CONNECTED) {
    if (advertised) MDNS.end();
    if (serving) server.end();
    serving = advertised = false;
    if (now - retryAt >= 15000) {
      retryAt = now;
      WiFi.reconnect();
    }
    return;
  }
  if (!serving) {
    server.begin();
    serving = true;
    retryAt = now - 5000;
  }
  if (!advertised && now - retryAt >= 5000) {
    retryAt = now;
    if (MDNS.begin(host)) {
      advertised = MDNS.addService("roomclimate", "tcp", kPort);
      if (!advertised) MDNS.end();
      else Serial.printf("Bonjour: %s.local\n", host);
    }
  }

  // One fresh frame per connection. Never replay a failed sample.
  NetworkClient client = server.accept();
  if (!client) return;
  if (valid && millis() - measuredAt < 4000) {
    char line[96];
    int count = climate::frame(line, sizeof(line), sample);
    if (count > 0 && count < (int)sizeof(line)) client.print(line);
  } else {
    client.print("{\"v\":1,\"error\":\"sensor\"}\n");
  }
  client.stop();
}
