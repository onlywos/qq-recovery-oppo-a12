import sys
path = sys.argv[1]
s = open(path).read()
pre = '''
\t// QQ flash confirmation info + size guard
\t{
\t\tgui_print("QQ File: %s (%llu bytes)\\n", filename.c_str(), total_bytes);
\t\tgui_print("QQ Target: %s (%llu bytes)\\n", flash_part->Display_Name.c_str(), flash_part->Size);
\t\tif (flash_part->Display_Name.find("SENSITIF") != string::npos)
\t\t\tgui_print("QQ PERINGATAN: partisi sensitif IMEI/kalibrasi!\\n");
\t\tchar qqbuf[128];
\t\tstring qqcmd = "/sbin/busybox md5sum \\"" + full_filename + "\\"";
\t\tFILE* qqfp = popen(qqcmd.c_str(), "r");
\t\tif (qqfp) { if (fgets(qqbuf, sizeof(qqbuf), qqfp)) gui_print("QQ md5 file: %.32s\\n", qqbuf); pclose(qqfp); }
\t\tif (total_bytes > flash_part->Size) {
\t\t\tgui_err("QQ file lebih besar dari partisi tujuan, flash dibatalkan.");
\t\t\treturn false;
\t\t}
\t}
'''
anchor = "\tDataManager::SetProgress(0.0);\n\tif (flash_part) {"
assert anchor in s and "QQ flash confirmation" not in s
s = s.replace(anchor, pre + anchor, 1)
old = """\t\tflash_part->Backup_FileName = filename;
\t\tif (!flash_part->Flash_Image(&part_settings))
\t\t\treturn false;"""
new = """\t\tflash_part->Backup_FileName = filename;
\t\tif (!flash_part->Flash_Image(&part_settings))
\t\t\treturn false;
\t\t// QQ verify: read back partition over file length, compare md5
\t\t{
\t\t\tchar qqbuf[128];
\t\t\tstring qqfile_md5, qqpart_md5;
\t\t\tstring qqcmd = "/sbin/busybox md5sum \\"" + full_filename + "\\"";
\t\t\tFILE* qqfp = popen(qqcmd.c_str(), "r");
\t\t\tif (qqfp) { if (fgets(qqbuf, sizeof(qqbuf), qqfp)) qqfile_md5.assign(qqbuf, 32); pclose(qqfp); }
\t\t\tchar qqnum[32];
\t\t\tsnprintf(qqnum, sizeof(qqnum), "%llu", total_bytes);
\t\t\tqqcmd = "/sbin/busybox head -c " + string(qqnum) + " " + flash_part->Actual_Block_Device + " | /sbin/busybox md5sum";
\t\t\tqqfp = popen(qqcmd.c_str(), "r");
\t\t\tif (qqfp) { if (fgets(qqbuf, sizeof(qqbuf), qqfp)) qqpart_md5.assign(qqbuf, 32); pclose(qqfp); }
\t\t\tgui_print("QQ md5 file: %s\\n", qqfile_md5.c_str());
\t\t\tgui_print("QQ md5 partisi: %s\\n", qqpart_md5.c_str());
\t\t\tif (!qqfile_md5.empty() && qqfile_md5 == qqpart_md5)
\t\t\t\tgui_print("QQ VERIFIKASI COCOK\\n");
\t\t\telse
\t\t\t\tgui_print("QQ VERIFIKASI TIDAK COCOK!\\n");
\t\t}"""
assert old in s
s = s.replace(old, new, 1)
open(path, "w").write(s)
print("QQ flash patch ok")
