"""Run the local installer checks on the JVM with a temporary cache and stub package manager."""
from pathlib import Path
import shutil
import subprocess
import tempfile

base = Path(__file__).resolve().parents[2]
source = (base/'tools/android/MainActivity.kt').read_text()
checks = source[source.index('    private fun picked173'):source.index('    private fun prompt173')]
assert 'call.method == "openLocalApk" && packageName == "com.unmillondeanuncios.app.direct"' in source
prep = (base/'tools/prepare_platforms.py').read_text()
block = prep[prep.index(' if a_direct:\n'):prep.index(" ET.SubElement(app,'service'")]
assert 'android.permission.REQUEST_INSTALL_PACKAGES' in block and 'path="uma-updates/"' in block
assert prep.count('REQUEST_INSTALL_PACKAGES') == 1
assert 'android.permission.INSTALL_PACKAGES' not in prep
assert 'Intent.FLAG_GRANT_READ_URI_PERMISSION' in source and 'Intent.FLAG_GRANT_WRITE_URI_PERMISSION' not in source

test = '''
import java.io.File
import java.security.MessageDigest
import android.content.pm.*

object Build { object VERSION { var SDK_INT = 26 } }
class Fixture(val cacheDir: File) {
    val packageName = "com.unmillondeanuncios.app.direct"
    val packageManager = PackageManager()
''' + checks + '''
    fun verify() {
        val pm = packageManager
        pm.installed = PackageInfo(packageName, "2.0.30", 173)
        val source = File(cacheDir, "file_picker/1/test.apk")
        source.parentFile.mkdirs()
        source.writeText("abc")
        val hash = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        val path = source.path
        fun rejected(status: String) {
            check(localApk172(path) == status)
            check(stage173(path, hash) == null)
            check(File(cacheDir, "uma-updates").listFiles().orEmpty().isEmpty())
        }
        rejected("apkUnreadable")
        pm.candidate = PackageInfo("other", "2.0.31", 174)
        rejected("apkOther")
        pm.candidate = PackageInfo(packageName, "2.0.31", 174, listOf("other"))
        rejected("apkOther")
        pm.candidate = PackageInfo(packageName, "2.0.31", 174, listOf("uma", "other"))
        rejected("apkUnreadable")
        pm.candidate = PackageInfo(packageName, "2.0.30", 173)
        rejected("apkSame")
        pm.candidate = PackageInfo(packageName, "2.0.29", 172)
        rejected("apkOlder")
        for (version in listOf("2.0.3", "2.0.30", "2.0.31-test", null)) {
            pm.candidate = PackageInfo(packageName, version, 174)
            rejected("apkUnreadable")
        }
        pm.candidate = PackageInfo(packageName, "2.1.0", 174)
        check(localApk172(path) == "apkNewer")
        for (bad in listOf("0".repeat(64), "abc", "", "a".repeat(65)))
            check(stage173(path, bad) == null)
        val outside = File(cacheDir, "file_picker_old/test.apk")
        outside.parentFile.mkdirs()
        outside.writeText("abc")
        check(stage173(outside.path, hash) == null)
        check(stage173(source.parent + "/../../file_picker_old/test.apk", hash) == null)
        source.writeText("edited")
        check(stage173(path, hash) == null)
        source.writeText("abc")
        val staged = checkNotNull(stage173(path, hash))
        check(staged.parentFile == File(cacheDir, "uma-updates"))
        source.writeText("replaced")
        check(staged.readText() == "abc")
        check(stage173(staged.path, hash) == null)
        check(staged.delete())
    }
}

fun main(args: Array<String>) {
    for (api in listOf(24, 26, 28, 36)) {
        Build.VERSION.SDK_INT = api
        Fixture(File(args.first(), api.toString())).verify()
        println("Local APK checks OK (API $api, simulated package metadata)")
    }
}
'''
stubs = '''
package android.content.pm
data class Signature(val id: String)
data class SigningInfo(val apkContentsSigners: List<Signature>?)
class PackageInfo(val packageName: String, val versionName: String?, val versionCode: Int,
                  ids: List<String> = listOf("uma")) {
    val signatures: List<Signature>? = ids.map { Signature(it) }
    val signingInfo: SigningInfo? = SigningInfo(signatures)
    val longVersionCode = versionCode.toLong()
}
class PackageManager {
    companion object { const val GET_SIGNING_CERTIFICATES = 2; const val GET_SIGNATURES = 1 }
    var candidate: PackageInfo? = null
    lateinit var installed: PackageInfo
    fun getPackageArchiveInfo(file: String, flags: Int) = candidate
    fun getPackageInfo(name: String, flags: Int) = installed
}
'''
with tempfile.TemporaryDirectory() as td:
    out = Path(td)
    (out/'Test.kt').write_text(test)
    (out/'Stubs.kt').write_text(stubs)
    lib = Path(shutil.which('gradle')).resolve().parents[1]/'lib'
    std = next(lib.glob('kotlin-stdlib-[0-9]*.jar'))
    subprocess.run(['java','-cp',str(lib/'*'),'org.jetbrains.kotlin.cli.jvm.K2JVMCompiler',
                    '-nowarn','-no-stdlib','-no-reflect','-cp',str(std),
                    '-d','classes','Test.kt','Stubs.kt'],cwd=out,check=True)
    subprocess.run(['java','-cp','classes:'+str(std),'TestKt',td],cwd=out,check=True)
