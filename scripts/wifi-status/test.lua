local adapter = require 'luci.model.codex_wifi'
local fixture = [[
phy#7
 Interface ath25
  mld_addr aa:bb:cc:dd:ee:ff
  ssid Shared MLO network
  type AP
  channel 89 (6395 MHz), width: 320 MHz, center1: 6265 MHz
 Interface ath2
  mld_addr 00:00:00:00:00:00
  ssid Main 6 GHz
  type AP
  channel 89 (6395 MHz), width: 320 MHz, center1: 6265 MHz
 Interface wifi2
  type AP
  channel 89 (6395 MHz), width: 320 MHz, center1: 6265 MHz
phy#4
 Interface mld0
  type AP
phy#5
 Interface ath0
  ssid Main 2.4 GHz
  type AP
  channel 1 (2412 MHz), width: 40 MHz, center1: 2422 MHz
 Interface wifi0
  type AP
  channel 1 (2412 MHz), width: 40 MHz, center1: 2422 MHz
phy#6
 Interface ath1
  ssid Main 5 GHz
  type AP
  channel 52 (5260 MHz), width: 160 MHz, center1: 5250 MHz
 Interface wifi1
  type AP
  channel 52 (5260 MHz), width: 160 MHz, center1: 5250 MHz
]]
local live = adapter.parse(fixture, function() return 0x1343 end)
assert(#live.radios == 3, 'MLO virtual PHY must not become a fourth physical radio')
assert(live.radios[1].name == 'wifi0' and live.radios[3].name == 'wifi2', 'Driver PHY enumeration must not determine radio order')
assert(live.radios[1].channel == 1 and live.radios[2].channel == 52 and live.radios[3].channel == 89, 'Use observed per-PHY primary channels')
assert(live.radios[3].band == '6 GHz' and live.radios[3].frequency == 6395 and live.radios[3].width == 320, 'Handle 6 GHz without applying a 5 GHz channel conversion')
assert(#live.radios[3].interfaces == 2 and live.radios[3].interfaces[2].mlo, 'Keep MLO AP links with their radio')
assert(live.radios[3].interfaces[1].ssid == 'Main 6 GHz', 'Preserve spaces in SSIDs')
local down = adapter.parse(fixture, function() return 0 end)
assert(not down.radios[1].up and down.radios[1].channel == nil, 'Do not report stale tuning as active when interfaces are down')
local absent = adapter.parse('', function() return nil end, {'wifi0','wifi1','wifi2'})
assert(#absent.radios == 3 and absent.radios[3].unavailable and absent.radios[3].channel == nil, 'Driver-query failure must preserve radios and report unknown status')
print('8 Wi-Fi parser checks passed')
