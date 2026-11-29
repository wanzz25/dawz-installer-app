class FieldDef {
  final String key, label, hint, def;
  final bool secret, multiline;
  const FieldDef(this.key, this.label, {this.hint = '', this.def = '', this.secret = false, this.multiline = false});
}

class ActionDef {
  final String id, group, title, desc, note;
  final List<FieldDef> fields;
  final bool quick;
  const ActionDef(this.id, this.group, this.title, this.desc, this.fields, {this.note = '', this.quick = false});
}

const fIp = FieldDef('ip', 'IP VPS', hint: 'contoh 103.12.34.56');
const fPw = FieldDef('password', 'Password root VPS', secret: true);
const fPanel = FieldDef('domainpanel', 'Domain panel', hint: 'panel.domainkamu.com');
const fNode = FieldDef('domainnode', 'Domain node', hint: 'node.domainkamu.com');
const fRam = FieldDef('ram', 'RAM node (angka)', hint: '16GB = 1600000', def: '40000000000');
const fToken = FieldDef('token', 'Perintah Auto Deploy dari panel',
    hint: 'cd /etc/pterodactyl && sudo wings configure --panel-url https://panel... --token ptla_... --node 1',
    multiline: true);
const fImg = FieldDef('imageUrl', 'Link foto background (http/https)', hint: 'https://...jpg');

const List<FieldDef> _base = [fIp, fPw];

const List<ActionDef> actions = [
  ActionDef('install_all', 'Install', 'Install ALL',
      'Panel + Wings + Node + auto setup (database host, nest TELOR + egg, allocation 1500-2000, start Wings)',
      [fIp, fPw, fPanel, fNode],
      note: 'Estimasi 20-45 menit. Domain panel & node harus sudah mengarah ke IP VPS (buat lewat tab Subdomain).'),
  ActionDef('install_panel', 'Install', 'Install Panel', "Pterodactyl Panel + SSL Let's Encrypt", [fIp, fPw, fPanel]),
  ActionDef('install_wings', 'Install', 'Install Wings', 'Wings + Docker + database host', [fIp, fPw, fPanel, fNode]),
  ActionDef('uninstall_all', 'Uninstall', 'Uninstall ALL', 'Hapus Panel + Wings', _base,
      note: 'Mendeteksi apa yang terpasang. Data panel & database akan terhapus.'),
  ActionDef('uninstall_panel', 'Uninstall', 'Uninstall Panel', 'Hapus Panel saja', _base),
  ActionDef('uninstall_wings', 'Uninstall', 'Uninstall Wings', 'Hapus Wings saja', _base),
  ActionDef('protect_install', 'Protect', 'Install Protect', 'Protect by DaWaStore + rollback otomatis kalau self-check gagal', _base),
  ActionDef('protect_uninstall', 'Protect', 'Uninstall Protect', 'Kembalikan file asli dari backup', _base),
  ActionDef('createnode', 'Tools', 'Create Node', 'Buat location + node di panel', [fIp, fPw, fNode, fRam]),
  ActionDef('swings', 'Tools', 'Start Wings (token)', 'Tempel perintah Auto Deploy dari panel, Wings akan dikonfigurasi & distart', [fIp, fPw, fToken]),
  ActionDef('cwings', 'Tools', 'Cek Wings', 'Status service Wings', _base, quick: true),
  ActionDef('tema_depend', 'Tema', 'Install Depend', 'Dependensi tema (Node/Yarn)', _base),
  ActionDef('tema_nebula', 'Tema', 'Install Tema Nebula', 'Tema Nebula', _base),
  ActionDef('tema_bg', 'Tema', 'Ubah Background', 'Ganti background panel', [fIp, fPw, fImg]),
  ActionDef('tema_bg_off', 'Tema', 'Hapus Background', 'Kembalikan background', _base),
  ActionDef('tema_off', 'Tema', 'Uninstall Tema', 'Kembali ke tema default', _base),
];
