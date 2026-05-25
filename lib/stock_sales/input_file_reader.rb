module StockSales
  class InputFileReader
    SOLR_TEXT_FIELDS = %w[series program c_title desc keywords category].freeze

    def initialize(file_name)
      @input_rows = self.read_file(file_name)
      @headers = self.headers
      @fields = ["id", "orig_format", "tape_id", "series", "program", "date_portrayed", "event_loc", "c_title", "desc", "keywords", "category", "start_tc", "end_tc", "duration", "broadcast_format", "aspect"]
    end

    def read_file(file_name)
      if File.extname(file_name) != ".csv"
        raise "Must be a .csv file"
      end
      IO.readlines(file_name)
    end

    def clean_row(row)
      row.chomp.split("\t")
    end

    def headers
      clean_row(@input_rows[0])  
    end

    def valid_row?(row)
      if row.size != @headers.size
        raise "An error occurred with clip #{row[0]}."
      else
        return true
      end
    end

    def ingest
      generate_all_hashes.each do |hash|
        clip = Clip.new 
        hash.each do |key, value|
          if key == 'id'
            clip["clip_id"] = value
          elsif value == 'NULL'
            clip["#{key}"] = nil
          else
            clip["#{key}"] = value 
          end
        end
        clip.save!
      end
    end

    def ingest_solr(solr = Blacklight.default_index.connection)
      docs = generate_solr_documents
      return [] if docs.empty?

      solr.add docs
      solr.commit
      docs
    end

    def generate_solr_documents
      generate_all_hashes.map { |hash| solr_document_hash(hash) }.reject { |doc| blank_value?(doc['id']) }
    end

    def solr_document_hash(hash)
      doc = normalize_nulls(hash)
      clip_id = doc['id']
      title = doc['c_title'] || doc['program'] || doc['series'] || clip_id

      {
        'id' => clip_id,
        'format' => 'Clip',
        'clip_id_s' => clip_id,
        'title_display' => title,
        'title_t' => title,
        'description_display' => doc['desc'],
        'description_t' => doc['desc'],
        'series_display' => doc['series'],
        'series_facet' => doc['series'],
        'program_display' => doc['program'],
        'program_facet' => doc['program'],
        'category_facet' => doc['category'],
        'keywords_t' => split_values(doc['keywords']),
        'keywords_facet' => split_values(doc['keywords']),
        'event_location_display' => doc['event_loc'],
        'date_portrayed_display' => doc['date_portrayed'],
        'start_timecode_display' => doc['start_tc'],
        'end_timecode_display' => doc['end_tc'],
        'duration_display' => doc['duration'],
        'broadcast_format_display' => doc['broadcast_format'],
        'aspect_display' => doc['aspect'],
        'text' => solr_text(doc)
      }.reject { |_key, value| blank_value?(value) }
    end

    def generate_all_hashes
      array = []
      for n in 1...(@input_rows.size)
        array << generate_hash(@input_rows[n]) 
      end
      array
    end

    def generate_hash(row)
      hash = Hash.new
      row = clean_row(row)
      if valid_row?(row)
        for i in 0...@headers.size
          if @fields.include?(@headers[i])
            hash[@headers[i]] = row[i]
          end
        end
      end
      hash.compact
    end

    private

    def normalize_nulls(hash)
      hash.each_with_object({}) do |(key, value), normalized|
        normalized[key] = value == 'NULL' ? nil : value
      end
    end

    def split_values(value)
      return nil if blank_value?(value)

      value.split(/[;,]/).map(&:strip).reject(&:empty?)
    end

    def solr_text(hash)
      SOLR_TEXT_FIELDS.map { |field| hash[field] }.reject { |value| blank_value?(value) }
    end

    def blank_value?(value)
      value.nil? || (value.respond_to?(:empty?) && value.empty?)
    end
  end
end
