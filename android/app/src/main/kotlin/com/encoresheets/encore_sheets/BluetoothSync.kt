package com.encoresheets.encore_sheets

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

/**
 * Bluetooth (classic RFCOMM) library sync between two Android devices.
 *
 * "encore/bluetooth" methods: `supported`, `ensureReady` (asks for the
 * permissions, then to turn Bluetooth on), `makeVisible` {seconds},
 * `connect` {address, uuid} → link id, `start` {id}, `write` {id, bytes},
 * `close` {id}. Event channels: "encore/bluetooth/accept" runs an RFCOMM
 * server (listen argument: the service UUID) while listened to (each connection: {id, name, address}),
 * "encore/bluetooth/scan" discovers devices while listened to (the whole
 * list each time it grows: [{name, address}]), and "encore/bluetooth/data"
 * carries what the links read (see [BluetoothLinks]).
 *
 * The activity forwards [onRequestPermissionsResult] and [onActivityResult].
 */
@SuppressLint("MissingPermission") // ensureReady asks first.
class BluetoothSync(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "encore/bluetooth")
    private val acceptChannel = EventChannel(messenger, "encore/bluetooth/accept")
    private val scanChannel = EventChannel(messenger, "encore/bluetooth/scan")
    private val dataChannel = EventChannel(messenger, "encore/bluetooth/data")
    private val adapter: BluetoothAdapter? =
        (activity.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager?)?.adapter
    private val links = BluetoothLinks()
    private val server = adapter?.let { links.Server(it) }
    private val scan = Scan()

    /** The call waiting on a permission or enable/discoverable answer. */
    private var pending: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
        scanChannel.setStreamHandler(scan)
        dataChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                links.dataSink = events
            }

            override fun onCancel(arguments: Any?) {
                links.dataSink = null
            }
        })
        server?.let { acceptChannel.setStreamHandler(it) }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "supported") {
            result.success(adapter != null)
            return
        }
        val adapter = adapter
        if (adapter == null) {
            result.error("unsupported", "No Bluetooth on this device", null)
            return
        }
        when (call.method) {
            "ensureReady" -> ensureReady(result)
            "makeVisible" -> {
                if (!begin(result)) return
                val seconds = call.argument<Int>("seconds") ?: 300
                val intent = Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE)
                    .putExtra(BluetoothAdapter.EXTRA_DISCOVERABLE_DURATION, seconds)
                start(intent, VISIBLE_REQUEST)
            }
            "connect" -> links.connect(
                adapter,
                call.argument<String>("address")!!,
                UUID.fromString(call.argument<String>("uuid")!!),
                result,
            )
            "start" -> links.start(call.argument<Int>("id")!!, result)
            "write" -> links.write(call.argument<Int>("id")!!, call.argument<ByteArray>("bytes")!!, result)
            "close" -> {
                links.close(call.argument<Int>("id")!!)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** Holds [result] for an answer from the system; false if one is waiting. */
    private fun begin(result: MethodChannel.Result): Boolean {
        if (pending != null) {
            result.error("busy", "Already asking", null)
            return false
        }
        pending = result
        return true
    }

    private fun finish(value: Boolean) {
        val r = pending ?: return
        pending = null
        r.success(value)
    }

    private fun start(intent: Intent, code: Int) {
        try {
            activity.startActivityForResult(intent, code)
        } catch (e: Exception) {
            finish(false)
        }
    }

    private fun permissions(): Array<String> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_ADVERTISE,
            )
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }

    private fun ensureReady(result: MethodChannel.Result) {
        if (!begin(result)) return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) { // Granted at install.
            enable()
            return
        }
        val missing = permissions().filter {
            activity.checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            enable()
        } else {
            activity.requestPermissions(missing.toTypedArray(), PERMISSION_REQUEST)
        }
    }

    private fun enable() {
        if (adapter?.isEnabled == true) {
            finish(true)
        } else {
            start(Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE), ENABLE_REQUEST)
        }
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        if (grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        ) {
            enable()
        } else {
            finish(false)
        }
        return true
    }

    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean {
        when (requestCode) {
            ENABLE_REQUEST -> finish(adapter?.isEnabled == true)
            VISIBLE_REQUEST -> finish(resultCode != Activity.RESULT_CANCELED)
            else -> return false
        }
        return true
    }

    /** Device discovery, bonded devices first, while the app listens. */
    private inner class Scan : EventChannel.StreamHandler {
        private var sink: EventChannel.EventSink? = null
        private val found = LinkedHashMap<String, String>()

        private val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                when (intent.action) {
                    BluetoothDevice.ACTION_FOUND -> {
                        val device = if (Build.VERSION.SDK_INT >= 33) {
                            intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE, BluetoothDevice::class.java)
                        } else {
                            @Suppress("DEPRECATION")
                            intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)
                        } ?: return
                        add(device)
                        emit()
                    }
                    // Keep looking while the app does: discovery stops by
                    // itself after about 12 s.
                    BluetoothAdapter.ACTION_DISCOVERY_FINISHED ->
                        if (sink != null) adapter?.startDiscovery()
                }
            }
        }

        private fun add(device: BluetoothDevice) {
            val name = try {
                device.name
            } catch (_: SecurityException) {
                null
            }
            val address = device.address
            // A later sighting may carry the name an earlier one lacked.
            if (name != null || address !in found) found[address] = name ?: address
        }

        private fun emit() {
            sink?.success(found.map { (address, name) -> mapOf("name" to name, "address" to address) })
        }

        override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
            val adapter = adapter
            if (adapter == null) {
                events.error("unsupported", "No Bluetooth on this device", null)
                return
            }
            stop()
            sink = events
            found.clear()
            try {
                adapter.bondedDevices?.forEach { add(it) }
            } catch (_: SecurityException) {
            }
            emit()
            val filter = IntentFilter().apply {
                addAction(BluetoothDevice.ACTION_FOUND)
                addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
            }
            if (Build.VERSION.SDK_INT >= 33) {
                activity.registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
            } else {
                activity.registerReceiver(receiver, filter)
            }
            try {
                adapter.cancelDiscovery()
                adapter.startDiscovery()
            } catch (e: SecurityException) {
                events.error("permission", e.message, null)
            }
        }

        override fun onCancel(arguments: Any?) = stop()

        fun stop() {
            if (sink == null) return
            sink = null
            try {
                activity.unregisterReceiver(receiver)
            } catch (_: IllegalArgumentException) {
            }
            try {
                adapter?.cancelDiscovery()
            } catch (_: SecurityException) {
            }
        }
    }

    fun dispose() {
        scan.stop()
        server?.stop()
        channel.setMethodCallHandler(null)
        acceptChannel.setStreamHandler(null)
        scanChannel.setStreamHandler(null)
        dataChannel.setStreamHandler(null)
        links.dispose()
        pending?.success(false)
        pending = null
    }

    companion object {
        private const val PERMISSION_REQUEST = 0x4254
        private const val ENABLE_REQUEST = 0x4255
        private const val VISIBLE_REQUEST = 0x4256
    }
}
