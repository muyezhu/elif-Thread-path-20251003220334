#!/usr/bin/env ruby

# Demonstration of QuiltPiece geometry extraction
# This shows how we extract complete boundary geometry for each quilt piece

require_relative 'lib/quilt_piece'
require_relative 'lib/quilt_graph'
require 'json'

puts "=" * 70
puts "QUILT PIECE GEOMETRY EXTRACTION DEMONSTRATION"
puts "=" * 70
puts "\nThis demonstration shows how we extract the complete geometric"
puts "boundary of each face (quilt piece) from the graph, preserving all"
puts "edge details to create cutting templates.\n\n"

# Create a sample quilt graph with curved edges
sample_graph = {
  vertices: {
    v1: [50, 50],
    v2: [150, 50],
    v3: [200, 150],
    v4: [150, 250],
    v5: [50, 250],
    v6: [0, 150]
  },
  edges: [
    [:v1, :v2],
    [:v2, :v3],
    [:v3, :v4],
    [:v4, :v5],
    [:v5, :v6],
    [:v6, :v1],
    [:v1, :v3],  # Interior edge
    [:v3, :v5],  # Interior edge
    [:v5, :v1]   # Interior edge
  ],
  # Detailed edges with polylines showing the actual curved paths
  detailed_edges: [
    { endpoints: [:v1, :v2], polyline: [[50, 50], [75, 45], [100, 50], [125, 55], [150, 50]] },
    { endpoints: [:v2, :v3], polyline: [[150, 50], [175, 75], [190, 100], [200, 125], [200, 150]] },
    { endpoints: [:v3, :v4], polyline: [[200, 150], [195, 175], [185, 200], [170, 225], [150, 250]] },
    { endpoints: [:v4, :v5], polyline: [[150, 250], [125, 252], [100, 250], [75, 248], [50, 250]] },
    { endpoints: [:v5, :v6], polyline: [[50, 250], [25, 225], [10, 200], [5, 175], [0, 150]] },
    { endpoints: [:v6, :v1], polyline: [[0, 150], [5, 125], [15, 100], [30, 75], [50, 50]] },
    { endpoints: [:v1, :v3], polyline: [[50, 50], [100, 100], [150, 125], [200, 150]] },
    { endpoints: [:v3, :v5], polyline: [[200, 150], [150, 175], [100, 200], [50, 250]] },
    { endpoints: [:v5, :v1], polyline: [[50, 250], [45, 175], [48, 100], [50, 50]] }
  ],
  faces: {
    0 => { 
      vertices: [:v1, :v2, :v3], 
      color: 0xFF6B6BFF  # Light red
    },
    1 => { 
      vertices: [:v3, :v4, :v5], 
      color: 0x6B9FFFFF  # Light blue
    },
    2 => { 
      vertices: [:v5, :v6, :v1], 
      color: 0x6BFF6BFF  # Light green
    },
    3 => { 
      vertices: [:v1, :v3, :v5], 
      color: 0xFFFF6BFF  # Light yellow (center triangle)
    }
  }
}

puts "GRAPH STRUCTURE:"
puts "  Vertices: #{sample_graph[:vertices].keys.join(', ')}"
puts "  Edges: #{sample_graph[:edges].length} edges"
puts "  Faces: #{sample_graph[:faces].length} faces\n\n"

# Extract face geometries
puts "EXTRACTING FACE GEOMETRIES..."
face_geometries = QuiltPiece.extract_face_geometries(sample_graph)

puts "Extracted #{face_geometries.length} face geometries:\n\n"

face_geometries.each do |face_id, geometry|
  puts "FACE #{face_id}:"
  puts "  Vertices: #{geometry[:vertices].join(' → ')} → #{geometry[:vertices].first}"
  puts "  Edges in boundary: #{geometry[:edges].length}"
  puts "  Color: #{'0x%08X' % geometry[:color] if geometry[:color]}"
  
  # Show the polyline detail for each edge
  puts "  Edge Geometry:"
  geometry[:edges].each_with_index do |edge, i|
    polyline = geometry[:polylines][i]
    if polyline
      puts "    Edge #{edge[0]}→#{edge[1]}: #{polyline.length} points"
      puts "      Start: #{polyline.first.inspect}"
      puts "      End: #{polyline.last.inspect}"
      if polyline.length > 2
        puts "      (includes #{polyline.length - 2} intermediate points for curves)"
      end
    end
  end
  puts
end

puts "=" * 70
puts "KEY INSIGHTS:"
puts "=" * 70
puts "\n1. Each face retains its complete boundary geometry, including all"
puts "   curves and intermediate points from the detailed_edges."
puts "\n2. The edges are ordered to form a continuous boundary that can be"
puts "   traced as a closed path."
puts "\n3. Each polyline preserves the exact shape of the edge, allowing for"
puts "   accurate SVG generation."
puts "\n4. The color information is preserved for each face, enabling proper"
puts "   visualization and fabric selection."
puts "\n5. This data structure can be directly converted to SVG paths that"
puts "   represent individual quilt pieces ready for cutting.\n"

# Generate SVG files
puts "=" * 70
puts "GENERATING SVG FILES..."
puts "=" * 70

# Generate individual piece SVGs
output_dir = "demo_quilt_pieces"
require 'fileutils'
FileUtils.mkdir_p(output_dir)

face_geometries.each do |face_id, geometry|
  svg = QuiltPiece.face_to_svg(geometry, padding: 20, stroke_width: 2)
  filename = "#{output_dir}/piece_#{face_id}.svg"
  File.write(filename, svg)
  puts "  Created: #{filename}"
end

# Generate combined SVG
combined_svg = QuiltPiece.all_pieces_to_svg(sample_graph, show_labels: true)
combined_filename = "#{output_dir}/all_pieces.svg"
File.write(combined_filename, combined_svg)
puts "  Created: #{combined_filename} (all pieces with labels)"

puts "\n✓ SVG files have been generated in the '#{output_dir}' directory."
puts "  These files show each quilt piece with its complete boundary geometry,"
puts "  ready to be used as cutting templates.\n"