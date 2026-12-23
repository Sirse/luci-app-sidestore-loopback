'use strict';
'require view';
'require form';

return view.extend({
	render: function() {
		var m, s, o;

		m = new form.Map('sidestore_loopback', _('SideStore Loopback'),
			_('Reflects traffic sent to the target IP back to the originating device so iOS apps can connect without localdevVPN.'));

		s = m.section(form.NamedSection, 'main', 'settings', _('Settings'));

		o = s.option(form.Flag, 'enabled', _('Enable Loopback'));
		o.rmempty = false;

		o = s.option(form.Value, 'target_ip', _('Target IPv4 Address'));
		o.depends('enabled', '1');
		o.retain = true;
		o.datatype = 'ip4addr("nomask")';
		o.validate = function(section_id, value) {
			return !/(^|\.)0\d/.test(value) || _('Remove leading zeros from the IPv4 address.');
		};
		o.default = '10.7.0.1';
		o.rmempty = false;

		o = s.option(form.DynamicList, 'iface', _('Interfaces'),
			_('Interfaces allowed to use the loopback (e.g. br-lan, wg0).'));
		o.depends('enabled', '1');
		o.retain = true;
		o.default = 'br-lan';
		o.rmempty = false;
		o.validate = function(section_id, value) {
			// Apply the same checks to the text input and saved DynamicList items.
			const names = value ? [value] : this.formvalue(section_id) || [];
			return names.every(name => name && name !== '.' && name !== '..' &&
				new Blob([name]).size <= 15 && !/[:\/%\s"\\*\x00-\x1f\x7f]/.test(name)) ||
				_('Use literal interface names of up to 15 bytes without spaces, double quotes, backslashes or wildcards.');
		};

		return m.render();
	}
});
