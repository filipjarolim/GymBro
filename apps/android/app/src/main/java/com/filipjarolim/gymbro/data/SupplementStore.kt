package com.filipjarolim.gymbro.data

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.serialization.builtins.ListSerializer
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

class SupplementStore(private val files: JsonFileStore) {
    private val _supplements = MutableStateFlow<List<Supplement>>(emptyList())
    private val _log = MutableStateFlow<List<SupplementLogEntry>>(emptyList())
    val supplements: StateFlow<List<Supplement>> = _supplements.asStateFlow()
    val log: StateFlow<List<SupplementLogEntry>> = _log.asStateFlow()

    init {
        reload()
    }

    fun reload() {
        _supplements.value = files.read(SUPPS, ListSerializer(Supplement.serializer()), emptyList())
        _log.value = files.read(LOG, ListSerializer(SupplementLogEntry.serializer()), emptyList())
    }

    fun save(supplement: Supplement) {
        _supplements.update { list ->
            val next = list.filterNot { it.id == supplement.id } + supplement
            files.write(SUPPS, ListSerializer(Supplement.serializer()), next)
            next.sortedBy { it.name.lowercase() }
        }
    }

    fun delete(id: String) {
        _supplements.update { list ->
            val next = list.filterNot { it.id == id }
            files.write(SUPPS, ListSerializer(Supplement.serializer()), next)
            next
        }
    }

    fun markTaken(supplementID: String) {
        _log.update { list ->
            val next = listOf(SupplementLogEntry(supplementID = supplementID)) + list
            files.write(LOG, ListSerializer(SupplementLogEntry.serializer()), next)
            next
        }
    }

    fun takenToday(supplementID: String): Boolean {
        val today = LocalDate.now()
        return _log.value.any {
            it.supplementID == supplementID && day(it.takenAt) == today
        }
    }

    private fun day(iso: String): LocalDate =
        runCatching {
            Instant.parse(iso).atZone(ZoneId.systemDefault()).toLocalDate()
        }.getOrDefault(LocalDate.now())

    companion object {
        private const val SUPPS = "supplements.json"
        private const val LOG = "supplement-log.json"
    }
}
