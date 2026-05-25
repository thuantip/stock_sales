require 'stock_sales/input_file_reader'

namespace :stock_sales do
  namespace :solr do
    desc 'Ingest stock sales CSV rows into Solr documents'
    task :ingest_csv, [:path] => :environment do |_task, args|
      path = args[:path]
      raise 'Usage: rake stock_sales:solr:ingest_csv[path/to/file.csv]' if path.nil?

      docs = StockSales::InputFileReader.new(path).ingest_solr
      puts "Indexed #{docs.size} Solr documents from #{path}"
    end
  end
end
