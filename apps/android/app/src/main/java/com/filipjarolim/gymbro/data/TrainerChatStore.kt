package com.filipjarolim.gymbro.data

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.serialization.builtins.ListSerializer

class TrainerChatStore(private val files: JsonFileStore) {
    private val _messages = MutableStateFlow<List<ChatMessage>>(emptyList())
    val messages: StateFlow<List<ChatMessage>> = _messages.asStateFlow()

    init {
        reload()
    }

    fun reload() {
        _messages.value = files.read(FILE, ListSerializer(ChatMessage.serializer()), emptyList())
    }

    fun sendUser(text: String) {
        val trimmed = text.trim()
        if (trimmed.isEmpty()) return
        append(ChatMessage(role = "user", text = trimmed))
        append(ChatMessage(role = "assistant", text = coachReply(trimmed)))
    }

    fun clear() {
        files.write(FILE, ListSerializer(ChatMessage.serializer()), emptyList<ChatMessage>())
        _messages.value = emptyList()
    }

    private fun append(message: ChatMessage) {
        _messages.update { list ->
            val next = list + message
            files.write(FILE, ListSerializer(ChatMessage.serializer()), next)
            next
        }
    }

    /** Mirrors iOS TrainerCoachAgent keyword stub — no invented workout data. */
    private fun coachReply(input: String): String {
        val lower = input.lowercase()
        return when {
            "protein" in lower || "food" in lower ->
                "Log meals in Food so we can talk numbers from what you actually ate. Aim for a steady protein target across the day."
            "rest" in lower || "sore" in lower ->
                "If you are sore, keep intensity honest and give the muscle a day. Use Journal to see what you hit recently."
            "workout" in lower || "train" in lower || "lift" in lower ->
                "Start a session from Home, add lifts, and log sets as you go. I will coach from your real history once it is on this phone."
            "hello" in lower || "hi" in lower || "hey" in lower ->
                "Hey. I am Bro. Ask about training, food, or rest — I stay grounded in what you log here."
            else ->
                "Got it. Keep logging workouts and food on this device so advice stays tied to your real sessions."
        }
    }

    companion object {
        private const val FILE = "trainer-chat.json"
    }
}
