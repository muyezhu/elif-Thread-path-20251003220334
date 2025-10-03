require 'set'

module QuiltPiece
  # Extract the complete boundary geometry for each face in the graph
  # Returns a hash of face_id => { vertices: [...], edges: [...], polylines: [...], color: ... }
  def self.extract_face_geometries(graph)
    return {} unless graph[:faces]
    
    face_geometries = {}
    
    # Build a mapping of edges to their detailed polylines if available
    edge_polylines = build_edge_polyline_map(graph)
    
    graph[:faces].each do |face_id, face_data|
      vertices = face_data[:vertices]
      next if vertices.nil? || vertices.empty?
      
      # Extract the edges that form the boundary of this face
      edges = extract_face_edges(vertices)
      
      # Get the polylines for each edge, preserving the winding order
      polylines = extract_face_polylines(vertices, edges, edge_polylines, graph[:vertices])
      
      face_geometries[face_id] = {
        vertices: vertices,
        edges: edges,
        polylines: polylines,
        color: face_data[:color]
      }
    end
    
    face_geometries
  end
  
  # Build a bidirectional map from edge endpoints to their polylines
  def self.build_edge_polyline_map(graph)
    edge_map = {}
    
    if graph[:detailed_edges]
      graph[:detailed_edges].each do |detailed_edge|
        endpoints = detailed_edge[:endpoints]
        polyline = detailed_edge[:polyline]
        
        # Store both directions since edges can be traversed either way
        edge_map[endpoints] = polyline
        edge_map[endpoints.reverse] = polyline.reverse
      end
    end
    
    # Fallback to straight lines for edges without detailed polylines
    if graph[:edges] && graph[:vertices]
      graph[:edges].each do |edge|
        u, v = edge
        unless edge_map[edge] || edge_map[edge.reverse]
          if graph[:vertices][u] && graph[:vertices][v]
            edge_map[edge] = [graph[:vertices][u], graph[:vertices][v]]
            edge_map[edge.reverse] = [graph[:vertices][v], graph[:vertices][u]]
          end
        end
      end
    end
    
    edge_map
  end
  
  # Extract the edges between consecutive vertices in the face boundary
  def self.extract_face_edges(vertices)
    edges = []
    vertices.each_with_index do |v, i|
      next_v = vertices[(i + 1) % vertices.length]
      edges << [v, next_v]
    end
    edges
  end
  
  # Extract polylines for the face boundary, maintaining proper orientation
  def self.extract_face_polylines(vertices, edges, edge_polylines, vertex_coords)
    polylines = []
    
    edges.each_with_index do |(u, v), i|
      # Try to find the polyline for this edge
      polyline = edge_polylines[[u, v]]
      
      if polyline.nil?
        # If no polyline found, create a straight line
        if vertex_coords[u] && vertex_coords[v]
          polyline = [vertex_coords[u], vertex_coords[v]]
        else
          next # Skip if we can't find vertex coordinates
        end
      else
        # Make a copy to avoid modifying the original
        polyline = polyline.dup
      end
      
      # For continuity, we might want to skip the first point of subsequent polylines
      # to avoid duplicating the junction points
      if i > 0 && polyline.length > 1
        polyline = polyline[1..-1]
      end
      
      polylines << polyline
    end
    
    polylines
  end
  
  # Generate an SVG string for a single quilt piece
  def self.face_to_svg(face_geometry, options = {})
    polylines = face_geometry[:polylines]
    color = face_geometry[:color]
    
    # Default options
    padding = options[:padding] || 20
    stroke_width = options[:stroke_width] || 1
    stroke_color = options[:stroke_color] || 'black'
    fill_opacity = options[:fill_opacity] || 0.8
    show_vertices = options[:show_vertices] || false
    
    # Calculate bounding box
    all_points = polylines.flatten(1)
    return "<svg />" if all_points.empty?
    
    xs = all_points.map { |pt| pt[0] }
    ys = all_points.map { |pt| pt[1] }
    min_x, max_x = xs.minmax
    min_y, max_y = ys.minmax
    
    # Calculate viewBox
    vb_x = min_x - padding
    vb_y = min_y - padding
    vb_width = (max_x - min_x) + 2 * padding
    vb_height = (max_y - min_y) + 2 * padding
    
    # Ensure minimum dimensions
    vb_width = [vb_width, padding * 2].max
    vb_height = [vb_height, padding * 2].max
    
    # Convert color from ChunkyPNG format to hex if needed
    fill_color = color_to_hex(color) if color
    fill_color ||= '#cccccc' # Default gray if no color
    
    # Build SVG path data
    path_data = build_svg_path(polylines)
    
    svg_lines = []
    svg_lines << '<?xml version="1.0" encoding="UTF-8"?>'
    svg_lines << "<svg xmlns=\"http://www.w3.org/2000/svg\" version=\"1.1\" width=\"100%\" height=\"100%\" viewBox=\"#{vb_x} #{vb_y} #{vb_width} #{vb_height}\">"
    
    # Add the face as a filled path
    svg_lines << "  <path d=\"#{path_data}\" fill=\"#{fill_color}\" fill-opacity=\"#{fill_opacity}\" stroke=\"#{stroke_color}\" stroke-width=\"#{stroke_width}\" />"
    
    # Optionally show vertices as circles
    if show_vertices && face_geometry[:vertices]
      face_geometry[:vertices].each do |v_id|
        if face_geometry[:vertex_coords] && face_geometry[:vertex_coords][v_id]
          x, y = face_geometry[:vertex_coords][v_id]
          svg_lines << "  <circle cx=\"#{x}\" cy=\"#{y}\" r=\"3\" fill=\"red\" />"
        end
      end
    end
    
    svg_lines << "</svg>"
    svg_lines.join("\n")
  end
  
  # Build SVG path data from polylines
  def self.build_svg_path(polylines)
    return "" if polylines.empty?
    
    path_commands = []
    
    polylines.each_with_index do |polyline, i|
      next if polyline.empty?
      
      if i == 0
        # Move to the first point
        x, y = polyline[0]
        path_commands << "M #{x} #{y}"
        
        # Line to subsequent points
        polyline[1..-1].each do |pt|
          x, y = pt
          path_commands << "L #{x} #{y}"
        end
      else
        # For subsequent polylines, just add the line segments
        polyline.each do |pt|
          x, y = pt
          path_commands << "L #{x} #{y}"
        end
      end
    end
    
    # Close the path
    path_commands << "Z"
    
    path_commands.join(" ")
  end
  
  # Convert ChunkyPNG color to hex string
  def self.color_to_hex(color)
    return nil unless color
    
    if color.is_a?(Integer)
      # ChunkyPNG color format
      r = (color >> 24) & 0xff
      g = (color >> 16) & 0xff
      b = (color >> 8) & 0xff
      "#%02x%02x%02x" % [r, g, b]
    elsif color.is_a?(String)
      # Already a hex string
      color
    elsif color.is_a?(Array) && color.length >= 3
      # RGB array
      "#%02x%02x%02x" % color[0..2]
    else
      nil
    end
  end
  
  # Generate a complete SVG with all quilt pieces laid out
  def self.all_pieces_to_svg(graph, options = {})
    face_geometries = extract_face_geometries(graph)
    
    return "<svg />" if face_geometries.empty?
    
    # Options
    padding = options[:padding] || 20
    stroke_width = options[:stroke_width] || 1
    stroke_color = options[:stroke_color] || 'black'
    fill_opacity = options[:fill_opacity] || 0.8
    show_labels = options[:show_labels] || false
    
    # Calculate overall bounding box
    all_points = []
    face_geometries.each do |_, geom|
      geom[:polylines].each do |polyline|
        all_points.concat(polyline)
      end
    end
    
    return "<svg />" if all_points.empty?
    
    xs = all_points.map { |pt| pt[0] }
    ys = all_points.map { |pt| pt[1] }
    min_x, max_x = xs.minmax
    min_y, max_y = ys.minmax
    
    # Calculate viewBox
    vb_x = min_x - padding
    vb_y = min_y - padding
    vb_width = (max_x - min_x) + 2 * padding
    vb_height = (max_y - min_y) + 2 * padding
    
    # Ensure minimum dimensions
    vb_width = [vb_width, padding * 2].max
    vb_height = [vb_height, padding * 2].max
    
    svg_lines = []
    svg_lines << '<?xml version="1.0" encoding="UTF-8"?>'
    svg_lines << "<svg xmlns=\"http://www.w3.org/2000/svg\" version=\"1.1\" width=\"100%\" height=\"100%\" viewBox=\"#{vb_x} #{vb_y} #{vb_width} #{vb_height}\">"
    
    # Add each face as a group
    face_geometries.each do |face_id, geom|
      svg_lines << "  <g id=\"face_#{face_id}\">"
      
      # Build path for this face
      path_data = build_svg_path(geom[:polylines])
      fill_color = color_to_hex(geom[:color]) || '#cccccc'
      
      svg_lines << "    <path d=\"#{path_data}\" fill=\"#{fill_color}\" fill-opacity=\"#{fill_opacity}\" stroke=\"#{stroke_color}\" stroke-width=\"#{stroke_width}\" />"
      
      # Add label if requested
      if show_labels
        # Calculate centroid for label placement
        centroid = calculate_polylines_centroid(geom[:polylines])
        if centroid
          cx, cy = centroid
          svg_lines << "    <text x=\"#{cx}\" y=\"#{cy}\" text-anchor=\"middle\" font-size=\"10\" fill=\"black\">#{face_id}</text>"
        end
      end
      
      svg_lines << "  </g>"
    end
    
    svg_lines << "</svg>"
    svg_lines.join("\n")
  end
  
  # Calculate centroid of polylines for label placement
  def self.calculate_polylines_centroid(polylines)
    all_points = polylines.flatten(1)
    return nil if all_points.empty?
    
    sum_x = all_points.map { |pt| pt[0] }.sum
    sum_y = all_points.map { |pt| pt[1] }.sum
    n = all_points.length
    
    [sum_x / n.to_f, sum_y / n.to_f]
  end
  
  # Export individual quilt pieces as separate SVG files
  def self.export_pieces_as_svgs(graph, output_dir, options = {})
    require 'fileutils'
    
    FileUtils.mkdir_p(output_dir)
    
    face_geometries = extract_face_geometries(graph)
    
    # Add vertex coordinates to each geometry for potential vertex display
    face_geometries.each do |face_id, geom|
      geom[:vertex_coords] = graph[:vertices]
    end
    
    exported_files = []
    
    face_geometries.each do |face_id, geom|
      filename = File.join(output_dir, "quilt_piece_#{face_id}.svg")
      svg_content = face_to_svg(geom, options)
      File.write(filename, svg_content)
      exported_files << filename
    end
    
    exported_files
  end
end