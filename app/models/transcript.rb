class Transcript < ApplicationRecord
  belongs_to :call
  def formatted_text
    timestamped_segments.map do |segment|
      "#{segment.fetch("speaker_label")}: #{segment.fetch("text")}"
    end.join("\n")
  end
end
