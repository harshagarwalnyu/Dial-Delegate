const feed = document.querySelector("[data-live-transcript]");

if (feed) {
  const { createConsumer } = await import(feed.dataset.cableModule);
  const consumer = createConsumer("/cable");

  consumer.subscriptions.create(
    { channel: "LiveTranscriptChannel", call_id: feed.dataset.callId },
    {
      connected() {
        this.perform("sync");
        feed.dataset.connected = "true";
      },

      disconnected() {
        delete feed.dataset.connected;
      },
      received(segment) {
        const lines = Array.from(feed.querySelectorAll("[data-transcript-segment]"));
        if (lines.some((line) => Number(line.dataset.sequence) === segment.sequence)) return;

        const line = document.createElement("p");
        line.setAttribute("data-transcript-segment", "");
        line.dataset.sequence = segment.sequence;
        line.textContent = `${segment.speaker_label}: ${segment.text}`;

        const laterLine = lines.find((entry) => Number(entry.dataset.sequence) > segment.sequence);
        feed.insertBefore(line, laterLine ?? null);
        feed.querySelector("[data-transcript-waiting]")?.remove();
      },
    },
  );
}