import sys
path = sys.argv[1]
s = open(path).read()
items = ""
for name, script in [("QQ Mount Vendor+System RW","qq-mount.sh"),("QQ Fstrim Data+Cache","qq-fstrim.sh"),("QQ Fsck SD Card","qq-fsck.sh"),("QQ Diagnostik","qq-diag.sh")]:
    items += ('\t\t\t\t<listitem name="%s">\n'
              '\t\t\t\t\t<actions>\n'
              '\t\t\t\t\t\t<action function="set">tw_back=advanced</action>\n'
              '\t\t\t\t\t\t<action function="set">tw_action=terminalcommand</action>\n'
              '\t\t\t\t\t\t<action function="set">tw_action_param=/system/bin/sh /sbin/%s</action>\n'
              '\t\t\t\t\t\t<action function="set">tw_action_text1=%s</action>\n'
              '\t\t\t\t\t\t<action function="set">tw_complete_text1=%s Selesai</action>\n'
              '\t\t\t\t\t\t<action function="page">action_page</action>\n'
              '\t\t\t\t\t</actions>\n'
              '\t\t\t\t</listitem>\n') % (name, script, name, name)
anchor = '<listitem name="{@reload_theme_btn=Reload Theme}">'
assert anchor in s and "QQ Diagnostik" not in s
s = s.replace(anchor, items + "\t\t\t\t" + anchor, 1)
open(path, "w").write(s)
print("QQ GUI patch ok")
