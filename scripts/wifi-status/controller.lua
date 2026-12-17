module('luci.controller.codex_wifi', package.seeall)

function index()
 local page = entry({'admin','status','qsdk_wifi'}, call('action_status'), nil)
 page.leaf = true
end

function action_status()
 local http = require 'luci.http'
 http.header('Cache-Control', 'no-store')
 http.prepare_content('application/json')
 http.write_json(require('luci.model.codex_wifi').collect())
end
