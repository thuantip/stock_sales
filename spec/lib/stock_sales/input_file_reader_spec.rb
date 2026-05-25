require 'rails_helper'
require 'stock_sales/input_file_reader'


describe StockSales::InputFileReader do
  let(:sample_input) { described_class.new('spec/fixtures/sample_input_file.csv') }

  describe '.new' do
    it 'accepts a filename' do
      expect {described_class.new('spec/fixtures/sample_input_file.csv')}.to_not raise_error
    end

    it 'raises an error if the file does not exist' do
      expect {described_class.new('file_that_does_not_exist.csv')}.to raise_error
    end

    it 'raises an error if the file is not a csv' do
      expect {described_class.new('spec/fixtures/sample_input_file.txt')}.to raise_error
    end
  end

  describe '#headers' do
    it 'returns an array of csv headers' do
      sample_input = described_class.new('spec/fixtures/sample_input_file.csv')
      expect(sample_input.headers).to eq ['Column 1', 'Column 2', 'Column 3']      
    end
  end

  describe '#clean_row' do
    it 'returns an array of cells from a string representing a row' do
      row = "a\tb\tc\n"
      expect(sample_input.clean_row(row)).to eq ["a", "b", "c"]
    end
  end

  describe '#valid_row?' do

    it 'raises an error when a cell is blank' do
      row = ["b", "a"]
      expect {sample_input.valid_row?(row)}.to raise_error(RuntimeError)
    end

    it 'returns true when no cells are blank' do
      row = ["a", "b", "c"]
      expect(sample_input.valid_row?(row)).to be true
    end
  end

  describe '#generate_hash' do
    it 'returns a hash with keys matching the headers declared in @fields' do
      row = "a\tb\tc\n"
      expect(described_class.new("spec/fixtures/sample_input_with_correct_headers.csv").generate_hash(row).keys).to eq ["id", "desc"]
    end

    it 'returns a hash with only the values matching keys declared in @fields' do
      row = "a\tb\tc\n"
      expect(described_class.new("spec/fixtures/sample_input_with_correct_headers.csv").generate_hash(row).values).to eq ["b", "c"]
      expect(sample_input.generate_hash(row).values).to eq []
    end    
  end

  describe '#generate_all_hashes' do
    it 'returns an array of hashes with each element corresponding to a row of input' do
      expect(described_class.new("spec/fixtures/sample_input_with_correct_headers.csv").generate_all_hashes).to eq [{'id'=>'cell 1,2', 'desc'=>'cell 1,3'}, {'id'=>'cell 2,2', 'desc'=>'cell 2,3'}]
    end
  end

  describe '#ingest' do
    it 'creates Clips from the input file' do
      described_class.new("spec/fixtures/sample_input_with_correct_headers.csv").ingest
      expect(Clip.first.clip_id).to eq "cell 1,2"
      expect(Clip.first.desc).to eq "cell 1,3"
    end
  end 

  describe '#generate_solr_documents' do
    it 'returns Solr document hashes from the input rows' do
      docs = described_class.new("spec/fixtures/sample_input_with_correct_headers.csv").generate_solr_documents

      expect(docs.first).to include(
        'id' => 'cell 1,2',
        'clip_id_s' => 'cell 1,2',
        'title_display' => 'cell 1,2',
        'description_display' => 'cell 1,3',
        'description_t' => 'cell 1,3',
        'format' => 'Clip'
      )
      expect(docs.first['text']).to eq ['cell 1,3']
    end
  end

  describe '#ingest_solr' do
    class FakeSolr
      attr_reader :documents
      attr_reader :committed

      def add(documents)
        @documents = documents
      end

      def commit
        @committed = true
      end
    end

    it 'adds generated documents to the provided Solr client and commits' do
      solr = FakeSolr.new

      docs = described_class.new("spec/fixtures/sample_input_with_correct_headers.csv").ingest_solr(solr)

      expect(solr.documents).to eq docs
      expect(solr.committed).to be true
    end
  end
end
