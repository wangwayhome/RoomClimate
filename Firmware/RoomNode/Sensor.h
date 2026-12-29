#pragma once
#include <stdint.h>
#include <stdio.h>

namespace climate {
struct Sample {
  float celsius;
  float humidity;
};

// SHT4x: each big-endian word has its own CRC-8 (polynomial 0x31).
inline uint8_t crc(const uint8_t *bytes) {
  uint8_t result = 0xFF;
  for (int i = 0; i < 2; ++i) {
    result ^= bytes[i];
    for (int bit = 0; bit < 8; ++bit) {
      result = (result & 0x80) ? (result << 1) ^ 0x31 : result << 1;
    }
  }
  return result;
}

inline bool decode(const uint8_t *bytes, Sample &sample) {
  if (crc(bytes) != bytes[2] || crc(bytes + 3) != bytes[5]) return false;
  const uint16_t t = (bytes[0] << 8) | bytes[1];
  const uint16_t h = (bytes[3] << 8) | bytes[4];
  sample.celsius = -45.0f + 175.0f * t / 65535.0f;
  float rh = -6.0f + 125.0f * h / 65535.0f;
  sample.humidity = rh < 0 ? 0 : (rh > 100 ? 100 : rh);
  return true;
}

inline int frame(char *out, size_t size, const Sample &sample) {
  return snprintf(out, size, "{\"v\":1,\"celsius\":%.2f,\"humidity\":%.2f}\n",
                  sample.celsius, sample.humidity);
}
}  // namespace climate
