-- Read-only QSDK status adapter. No configuration writes or iwconfig keys.
local M = {}

local function nonzero_mac(value)
 return value and value ~= '00:00:00:00:00:00'
end

function M.parse(text, flags, fallback_names)
 local phys, current_phy, current = {}, nil, nil
 for line in (text .. '\n'):gmatch('([^\n]*)\n') do
  local phy = line:match('^phy#(%d+)')
  local name = line:match('^%s+Interface%s+([%w_.%-]+)%s*$')
  if phy then
   current_phy = { name = 'phy' .. phy, interfaces = {} }
   phys[#phys + 1] = current_phy
   current = nil
  elseif name and current_phy then
   current = { name = name }
   current_phy.interfaces[#current_phy.interfaces + 1] = current
  elseif current then
   current.ssid = line:match('^%s+ssid%s+(.*)$') or current.ssid
   current.mode = line:match('^%s+type%s+(.+)$') or current.mode
   current.bssid = line:match('^%s+addr%s+([%x:]+)') or current.bssid
   current.mld_address = line:match('^%s+mld_addr%s+([%x:]+)') or current.mld_address
   local channel, frequency = line:match('^%s+channel%s+(%d+)%s+%((%d+)%s+MHz%)')
   if channel then
    current.channel, current.frequency = tonumber(channel), tonumber(frequency)
    current.width = tonumber(line:match('width:%s*(%d+)%s+MHz'))
   end
   current.txpower = tonumber(line:match('^%s+txpower%s+([%d.%-]+)%s+dBm')) or current.txpower
  end
 end

 local radios, seen = {}, {}
 for _, phy in ipairs(phys) do
  for _, device in ipairs(phy.interfaces) do
   if device.name:match('^wifi%d+$') then
    local radio = {name=device.name, phy=phy.name, up=false, interfaces={}}
    local primary
    for _, iface in ipairs(phy.interfaces) do
     local flag = flags and flags(iface.name)
     iface.up = flag ~= nil and flag % 2 == 1 or false
     iface.mlo = nonzero_mac(iface.mld_address) and true or false
     if iface.name ~= device.name then
      radio.interfaces[#radio.interfaces + 1] = iface
     end
     -- A live AP/client is preferred to the radio's control interface.
     if iface.up and iface.channel and (not primary or
       (not iface.mlo and primary.mlo) or
       (iface.ssid and not primary.ssid)) then
      primary = iface
     end
    end
    if primary then
     radio.up = true
     radio.channel, radio.frequency, radio.width = primary.channel, primary.frequency, primary.width
     radio.txpower = primary.txpower
     if primary.frequency >= 5925 then radio.band = '6 GHz'
     elseif primary.frequency >= 4900 then radio.band = '5 GHz'
     elseif primary.frequency >= 2400 and primary.frequency <= 2500 then radio.band = '2.4 GHz'
     end
    end
    table.sort(radio.interfaces, function(a,b) return a.name < b.name end)
    radios[#radios + 1], seen[radio.name] = radio, true
   end
  end
 end
 for _, name in ipairs(fallback_names or {}) do
  if name:match('^wifi%d+$') and not seen[name] then
   radios[#radios + 1] = {name=name,up=false,unavailable=true,interfaces={}}
  end
 end
 table.sort(radios, function(a,b)
  return tonumber(a.name:match('%d+$')) < tonumber(b.name:match('%d+$'))
 end)
 return {radios=radios,source='iw dev'}
end

function M.collect()
 local fs = require 'nixio.fs'
 local sys = require 'luci.sys'
 local names = {}
 for path in fs.glob('/sys/class/net/wifi[0-9]*') or function() end do
  names[#names + 1] = path:match('([^/]+)$')
 end
 local text = sys.exec('/usr/sbin/iw dev 2>/dev/null')
 return M.parse(text, function(name)
  if not name:match('^[%w_.%-]+$') then return nil end
  local hex = (fs.readfile('/sys/class/net/' .. name .. '/flags') or ''):match('0x(%x+)')
  return hex and tonumber(hex,16) or nil
 end, names)
end

return M
