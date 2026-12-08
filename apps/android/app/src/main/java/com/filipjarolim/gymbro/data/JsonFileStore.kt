package com.filipjarolim.gymbro.data

import android.content.Context
import kotlinx.serialization.KSerializer
import kotlinx.serialization.json.Json
import java.io.File

class JsonFileStore(context: Context) {
    private val dir = File(context.filesDir, "gymbro").also { it.mkdirs() }
    val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
        prettyPrint = false
    }

    fun file(name: String): File = File(dir, name)

    fun <T> read(name: String, serializer: KSerializer<T>, default: T): T {
        val f = file(name)
        if (!f.exists()) return default
        return runCatching {
            json.decodeFromString(serializer, f.readText())
        }.getOrDefault(default)
    }

    fun <T> write(name: String, serializer: KSerializer<T>, value: T) {
        file(name).writeText(json.encodeToString(serializer, value))
    }

    fun delete(name: String) {
        file(name).delete()
    }
}
