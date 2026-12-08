package com.encoresheets.encore_sheets

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothServerSocket
import android.bluetooth.BluetoothSocket
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/**
 * Open RFCOMM connections for library sync, each known by an id. Bytes read
 * from a socket go to the app on the multiplexed "encore/bluetooth/data"
 * channel as `{id, bytes}`, then `{id, done}` when the socket ends. Reading
 * starts only when the app calls [start], after it is ready to hear. Writes
 * run in order on one thread per connection; connecting and accepting run
 * on their own threads. Nothing here blocks the main thread. The service
 * UUID (DeviceProtocol.bluetoothUuid) comes from the app.
 */
@SuppressLint("MissingPermission") // BluetoothSync asks before any of this.
class BluetoothLinks {
    private val main = Handler(Looper.getMainLooper())
    private val nextId = AtomicInteger(1)
    private val links = ConcurrentHashMap<Int, Link>()

    /** The app's listener on the data channel (main thread only). */
    var dataSink: EventChannel.EventSink? = null

    private inner class Link(val id: Int, val socket: BluetoothSocket) {
        val writer: ExecutorService = Executors.newSingleThreadExecutor()
        @Volatile var closed = false
        var reader: Thread? = null

        fun read() {
            val t = Thread({
                val buffer = ByteArray(64 * 1024)
                var error: String? = null
                try {
                    val input = socket.inputStream
                    while (true) {
                        val n = input.read(buffer)
                        if (n < 0) break
                        if (n == 0) continue
                        val bytes = buffer.copyOf(n)
                        main.post { dataSink?.success(mapOf("id" to id, "bytes" to bytes)) }
                    }
                } catch (e: IOException) {
                    if (!closed) error = e.message ?: "read failed"
                }
                main.post {
                    dataSink?.success(mapOf("id" to id, "done" to true, "error" to error))
                }
                close()
            }, "bt-read-$id")
            reader = t
            t.start()
        }

        fun close() {
            if (closed) return
            closed = true
            links.remove(id)
            try {
                socket.close()
            } catch (_: IOException) {
            }
            writer.shutdown()
        }
    }

    private fun add(socket: BluetoothSocket): Int {
        val id = nextId.getAndIncrement()
        links[id] = Link(id, socket)
        return id
    }

    /** Connects to [address] on a thread; answers the link id. */
    fun connect(adapter: BluetoothAdapter, address: String, uuid: UUID, result: MethodChannel.Result) {
        Thread({
            var socket: BluetoothSocket? = null
            try {
                adapter.cancelDiscovery()
                val device = adapter.getRemoteDevice(address)
                socket = device.createRfcommSocketToServiceRecord(uuid)
                socket.connect()
                val id = add(socket)
                main.post { result.success(id) }
            } catch (e: Exception) {
                try {
                    socket?.close()
                } catch (_: IOException) {
                }
                main.post { result.error("unreachable", e.message, null) }
            }
        }, "bt-connect").start()
    }

    /** Starts reading link [id]. */
    fun start(id: Int, result: MethodChannel.Result) {
        val link = links[id]
        if (link == null) {
            result.error("closed", "No such connection", null)
            return
        }
        if (link.reader == null) link.read()
        result.success(null)
    }

    /** Writes [bytes] to link [id]; answers once they are written. */
    fun write(id: Int, bytes: ByteArray, result: MethodChannel.Result) {
        val link = links[id]
        if (link == null || link.closed) {
            result.error("closed", "Connection closed", null)
            return
        }
        try {
            link.writer.execute {
                try {
                    link.socket.outputStream.write(bytes)
                    main.post { result.success(null) }
                } catch (e: IOException) {
                    link.close()
                    main.post { result.error("lost", e.message, null) }
                }
            }
        } catch (e: Exception) { // Rejected: closed meanwhile.
            result.error("closed", "Connection closed", null)
        }
    }

    /** Closes link [id], once what was queued has gone out. */
    fun close(id: Int) {
        val link = links[id] ?: return
        try {
            link.writer.execute { link.close() }
        } catch (_: Exception) {
            link.close()
        }
    }

    /** An RFCOMM server, from the app's listen (argument: the service UUID) to its cancel. */
    inner class Server(private val adapter: BluetoothAdapter) : EventChannel.StreamHandler {
        private var server: BluetoothServerSocket? = null

        override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
            stop()
            val s = try {
                val uuid = UUID.fromString(arguments as String)
                adapter.listenUsingRfcommWithServiceRecord("Encore Sheets sync", uuid)
            } catch (e: Exception) {
                events.error("unavailable", e.message, null)
                return
            }
            server = s
            Thread({
                while (true) {
                    val socket = try {
                        s.accept()
                    } catch (e: IOException) {
                        break // Closed by stop(), or Bluetooth went off.
                    }
                    val id = add(socket)
                    val device = socket.remoteDevice
                    val name = try {
                        device.name
                    } catch (_: SecurityException) {
                        null
                    }
                    main.post {
                        if (server === s) {
                            events.success(
                                mapOf("id" to id, "name" to (name ?: device.address), "address" to device.address)
                            )
                        } else {
                            close(id)
                        }
                    }
                }
                main.post { if (server === s) events.endOfStream() }
            }, "bt-accept").start()
        }

        override fun onCancel(arguments: Any?) = stop()

        fun stop() {
            val s = server ?: return
            server = null
            try {
                s.close()
            } catch (e: IOException) {
                Log.w("BluetoothLinks", "server close: ${e.message}")
            }
        }
    }

    fun dispose() {
        for (link in links.values.toList()) link.close()
    }
}
