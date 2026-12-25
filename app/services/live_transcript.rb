class LiveTranscript
  def self.publish!(call:, sequence:, speaker:, text:)
    new_segment = call.with_lock do
      transcript = Transcript.find_or_initialize_by(call_id: call.id)
      segments = transcript.timestamped_segments
      next if segments.any? { |segment| segment.fetch("sequence") == sequence }

      segment = {
        "sequence" => sequence,
        "timestamp" => Time.current.iso8601,
        "speaker_label" => speaker,
        "text" => text
      }

      transcript.update!(
        timestamped_segments: (segments + [ segment ]).sort_by { |entry| entry.fetch("sequence") }
      )
      segment
    end

    LiveTranscriptChannel.broadcast_to(call, new_segment) if new_segment
  end
end
