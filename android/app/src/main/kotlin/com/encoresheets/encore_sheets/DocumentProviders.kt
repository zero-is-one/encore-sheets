package com.encoresheets.encore_sheets

import android.content.Context
import android.content.Intent
import android.provider.DocumentsContract
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * `encore/document_providers`: `packages` answers the package of each app
 * that offers files to the system file picker (Google Drive, Dropbox…),
 * so the Import menu can name them under "From Files".
 */
object DocumentProviders {
    fun register(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "encore/document_providers")
            .setMethodCallHandler { call, result ->
                if (call.method != "packages") return@setMethodCallHandler result.notImplemented()
                val intent = Intent(DocumentsContract.PROVIDER_INTERFACE)
                val packages = context.packageManager
                    .queryIntentContentProviders(intent, 0)
                    .mapNotNull { it.providerInfo?.packageName }
                    .distinct()
                result.success(packages)
            }
    }
}
