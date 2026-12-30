// Author: Mallrec
package com.mallrec.daily21;

import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.net.Uri;
import android.provider.Settings;
import androidx.core.content.FileProvider;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Arrays;
import javax.net.ssl.HttpsURLConnection;

// 每次请求独立使用一个实例。网络、磁盘和包信息检查都在 Qt 工作线程执行。
public final class UpdateTransfer {
    public static final class Provider extends FileProvider {}
    private static final String STORE = "https://mallrec.xyz/store/";
    private static final String PACKAGE = "com.mallrec.daily21";
    private final Context app;
    private final File directory;
    private final File apk;
    private volatile boolean cancelled;
    private volatile HttpsURLConnection downloading;
    public volatile long received;

    public UpdateTransfer(Context context) {
        app = context.getApplicationContext();
        directory = new File(app.getCacheDir(), "updates");
        apk = new File(directory, "21-daily.apk");
    }

    private HttpsURLConnection open(String path) throws IOException {
        HttpsURLConnection connection = (HttpsURLConnection) new URL(STORE + path).openConnection();
        connection.setInstanceFollowRedirects(false);
        connection.setUseCaches(false);
        connection.setConnectTimeout(10000);
        connection.setReadTimeout(15000);
        connection.setRequestProperty("Accept-Encoding", "identity");
        return connection;
    }

    public String check(int code) {
        HttpsURLConnection connection = null;
        try {
            connection = open("api/apps/" + PACKAGE + "/update?versionCode=" + code);
            if (connection.getResponseCode() != 200) return "";
            try (InputStream input = connection.getInputStream()) {
                ByteArrayOutputStream bytes = new ByteArrayOutputStream();
                byte[] buffer = new byte[4096];
                for (int n; (n = input.read(buffer)) != -1;) {
                    if (cancelled || bytes.size() + n > 65536) return "";
                    bytes.write(buffer, 0, n);
                }
                return new String(bytes.toByteArray(), StandardCharsets.UTF_8);
            }
        } catch (IOException | RuntimeException e) {
            return "";
        } finally {
            if (connection != null) connection.disconnect();
        }
    }

    public void cancel() {
        cancelled = true;
        HttpsURLConnection connection = downloading;
        if (connection != null) new Thread(connection::disconnect, "CancelUpdate").start();
    }

    private static String hex(byte[] bytes) {
        StringBuilder result = new StringBuilder();
        for (byte b : bytes) {
            result.append(Character.forDigit((b & 255) >>> 4, 16));
            result.append(Character.forDigit(b & 15, 16));
        }
        return result.toString();
    }

    public String download(int code, long size, String sha, String signer) {
        HttpsURLConnection connection = null;
        File partial = null;
        received = 0;
        try {
            PackageManager pm = app.getPackageManager();
            PackageInfo current = pm.getPackageInfo(PACKAGE, PackageManager.GET_SIGNING_CERTIFICATES);
            Signature[] signatures = current.signingInfo.getApkContentsSigners();
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            if (signatures.length != 1 ||
                !hex(digest.digest(signatures[0].toByteArray())).equalsIgnoreCase(signer))
                return "signer";
            if (code <= current.getLongVersionCode()) return "invalid";
            if (!directory.isDirectory() && !directory.mkdirs()) return "storage";
            if (apk.exists() && !apk.delete()) return "storage";
            if (directory.getUsableSpace() < size) return "storage";
            partial = File.createTempFile("download-", ".apk", directory);
            connection = open("download/" + PACKAGE + "/" + code);
            downloading = connection;
            if (cancelled) return "cancel";
            if (connection.getResponseCode() != 200) return "network";
            try (InputStream input = connection.getInputStream();
                 FileOutputStream output = new FileOutputStream(partial)) {
                byte[] buffer = new byte[65536];
                for (int n; !cancelled && (n = input.read(buffer)) != -1;) {
                    if (received + n > size) return "invalid";
                    output.write(buffer, 0, n);
                    digest.update(buffer, 0, n);
                    received += n;
                }
            }
            if (cancelled) return "cancel";
            if (received != size || !hex(digest.digest()).equalsIgnoreCase(sha)) return "invalid";
            PackageInfo candidate = pm.getPackageArchiveInfo(partial.getPath(), PackageManager.GET_SIGNING_CERTIFICATES);
            if (candidate == null || !PACKAGE.equals(candidate.packageName)
                    || candidate.getLongVersionCode() != code || candidate.signingInfo == null
                    || !Arrays.equals(signatures, candidate.signingInfo.getApkContentsSigners()))
                return "invalid";
            if (cancelled) return "cancel";
            if (!partial.renameTo(apk)) return "storage";
            return "ready";
        } catch (IOException e) {
            return "network";
        } catch (PackageManager.NameNotFoundException | NoSuchAlgorithmException | RuntimeException e) {
            return "invalid";
        } finally {
            downloading = null;
            if (connection != null) connection.disconnect();
            if (partial != null) partial.delete();
        }
    }

    public boolean canInstall() {
        return app.getPackageManager().canRequestPackageInstalls();
    }

    // 从私有缓存只读分享给系统安装器。授权后由用户再次点击继续。
    public String install() {
        try {
            if (!apk.isFile()) return "missing";
            if (!app.getPackageManager().canRequestPackageInstalls()) {
                Intent settings = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:" + PACKAGE));
                app.startActivity(settings.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                return "permission";
            }
            Uri uri = FileProvider.getUriForFile(app, PACKAGE + ".updates", apk);
            Intent intent = new Intent(Intent.ACTION_VIEW);
            intent.setDataAndType(uri, "application/vnd.android.package-archive");
            // 避免系统复用上次仍停留在“安装成功”的安装器任务。
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK
                    | Intent.FLAG_ACTIVITY_MULTIPLE_TASK | Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS);
            app.startActivity(intent);
            return "opened";
        } catch (RuntimeException e) {
            return "failed";
        }
    }
}
