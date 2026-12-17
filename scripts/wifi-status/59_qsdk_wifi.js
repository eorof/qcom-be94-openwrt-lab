'use strict';
'require baseclass';
'require request';

function detail(label, value) {
 return E('div', {class:'tr'}, [E('div', {class:'td',style:'width:35%'}, label), E('div', {class:'td'}, value)]);
}

return baseclass.extend({
 title: _('Wireless'),
 load: function() {
  return request.get(L.url('admin/status/qsdk_wifi')).then(function(response) {
   if (!response.ok) throw new Error('Wireless status request failed: HTTP ' + response.status);
   return response.json();
  });
 },
 render: function(data) {
  var container = E('div', {class:'qsdk-radio-status'});
  (data.radios || []).forEach(function(radio) {
   var title = radio.name + (radio.band ? ' — ' + radio.band : '');
   var body = E('div', {class:'ifacebox-body left'}, [
    E('div', {class:'table'}, [
     detail(_('Status'), radio.unavailable ? _('Unavailable') : radio.up ? _('Active') : _('Down')),
     detail(_('Channel'), radio.channel != null ? String(radio.channel) : '—'),
     detail(_('Frequency'), radio.frequency != null ? (radio.frequency / 1000).toFixed(3) + ' GHz' : '—'),
     detail(_('Channel Width'), radio.width != null ? radio.width + ' MHz' : '—')
    ])
   ]);
   var rows = (radio.interfaces || []).filter(function(iface) {return iface.ssid != null;});
   if (rows.length) {
    body.appendChild(E('div', {class:'table'}, [
     E('div', {class:'tr table-titles'}, [E('div',{class:'th'},_('Interface')),E('div',{class:'th'},_('SSID')),E('div',{class:'th'},_('Mode')),E('div',{class:'th'},_('Status'))])
    ].concat(rows.map(function(iface) {
     return E('div', {class:'tr'}, [
      E('div',{class:'td'},iface.name), E('div',{class:'td'},iface.ssid),
      E('div',{class:'td'},(iface.mode || '—') + (iface.mlo ? ' (MLO link)' : '')),
      E('div',{class:'td'},iface.up ? _('Active') : _('Down'))
     ]);
    }))));
   }
   container.appendChild(E('div', {class:'ifacebox',style:'display:block;width:100%;margin-bottom:1em','data-radio':radio.name,'data-channel':radio.channel != null ? String(radio.channel) : ''}, [
    E('div', {class:'ifacebox-head center' + (radio.up ? ' active' : '')}, E('strong', {}, title)), body
   ]));
  });
  if (!container.children.length) container.appendChild(E('em', {}, _('Wireless status is unavailable')));
  return container;
 }
});
