#include "../Firmware/RoomNode/Sensor.h"
#include <initializer_list>
#include <cstdio>
#include <cassert>
#include <cmath>
#include <cstring>

int main() {
  uint8_t test[] = {0xBE, 0xEF};
  assert(climate::crc(test) == 0x92);
  uint8_t bytes[] = {0x66, 0x66, 0, 0x80, 0, 0};
  bytes[2] = climate::crc(bytes);
  bytes[5] = climate::crc(bytes + 3);
  climate::Sample sample{};
  assert(climate::decode(bytes, sample));
  assert(std::abs(sample.celsius - 25) < 0.01);
  assert(std::abs(sample.humidity - 56.5) < 0.01);
  char packet[96];
  int count = climate::frame(packet, sizeof(packet), sample);
  assert(count > 0 && count < 96);
  assert(std::strcmp(packet, "{\"v\":1,\"celsius\":25.00,\"humidity\":56.50}\n") == 0);
  for (int i = 0; i < 6; ++i) {
    bytes[i] ^= 1;
    assert(!climate::decode(bytes, sample));
    bytes[i] ^= 1;
  }
  for (int limit : {0, 255}) {
    bytes[3] = bytes[4] = limit;
    bytes[5] = climate::crc(bytes + 3);
    assert(climate::decode(bytes, sample));
    assert(sample.humidity == (limit ? 100 : 0));
  }
  std::fputs(packet, stdout);
}
