require 'spec_helper'
require 'quilt_piece'
require 'quilt_graph'
require 'chunky_png'

RSpec.describe QuiltPiece do
  describe '.extract_face_geometries' do
    it 'extracts geometry for a simple square with two faces' do
      # Create a simple square graph with faces
      graph = {
        vertices: {
          v1: [0, 0],
          v2: [10, 0],
          v3: [10, 10],
          v4: [0, 10]
        },
        edges: [
          [:v1, :v2],
          [:v2, :v3],
          [:v3, :v4],
          [:v4, :v1]
        ],
        faces: {
          0 => { vertices: [:v1, :v2, :v3, :v4], color: ChunkyPNG::Color.rgb(255, 0, 0) },
          1 => { vertices: [:v4, :v3, :v2, :v1], color: ChunkyPNG::Color.rgb(0, 0, 255) }
        }
      }
      
      geometries = QuiltPiece.extract_face_geometries(graph)
      
      expect(geometries.keys).to contain_exactly(0, 1)
      expect(geometries[0][:vertices]).to eq([:v1, :v2, :v3, :v4])
      expect(geometries[0][:edges].length).to eq(4)
      expect(geometries[0][:polylines]).to be_an(Array)
      expect(geometries[0][:color]).to eq(ChunkyPNG::Color.rgb(255, 0, 0))
    end
    
    it 'handles graphs with detailed edges' do
      graph = {
        vertices: {
          v1: [0, 0],
          v2: [10, 0],
          v3: [10, 10]
        },
        edges: [
          [:v1, :v2],
          [:v2, :v3],
          [:v3, :v1]
        ],
        detailed_edges: [
          { endpoints: [:v1, :v2], polyline: [[0, 0], [5, 1], [10, 0]] },
          { endpoints: [:v2, :v3], polyline: [[10, 0], [11, 5], [10, 10]] },
          { endpoints: [:v1, :v3], polyline: [[0, 0], [5, 5], [10, 10]] }
        ],
        faces: {
          0 => { vertices: [:v1, :v2, :v3], color: nil }
        }
      }
      
      geometries = QuiltPiece.extract_face_geometries(graph)
      
      expect(geometries[0][:polylines]).to be_an(Array)
      expect(geometries[0][:polylines].length).to eq(3)
      # Check that polylines contain the curved paths
      expect(geometries[0][:polylines][0]).to include([5, 1])
    end
    
    it 'returns empty hash for graph without faces' do
      graph = {
        vertices: { v1: [0, 0], v2: [10, 0] },
        edges: [[:v1, :v2]]
      }
      
      geometries = QuiltPiece.extract_face_geometries(graph)
      expect(geometries).to eq({})
    end
  end
  
  describe '.build_edge_polyline_map' do
    it 'creates bidirectional mapping of edges to polylines' do
      graph = {
        vertices: {
          v1: [0, 0],
          v2: [10, 0]
        },
        edges: [[:v1, :v2]],
        detailed_edges: [
          { endpoints: [:v1, :v2], polyline: [[0, 0], [5, 1], [10, 0]] }
        ]
      }
      
      edge_map = QuiltPiece.build_edge_polyline_map(graph)
      
      expect(edge_map[[:v1, :v2]]).to eq([[0, 0], [5, 1], [10, 0]])
      expect(edge_map[[:v2, :v1]]).to eq([[10, 0], [5, 1], [0, 0]])
    end
    
    it 'falls back to straight lines for edges without detailed polylines' do
      graph = {
        vertices: {
          v1: [0, 0],
          v2: [10, 0],
          v3: [10, 10]
        },
        edges: [[:v1, :v2], [:v2, :v3]]
      }
      
      edge_map = QuiltPiece.build_edge_polyline_map(graph)
      
      expect(edge_map[[:v1, :v2]]).to eq([[0, 0], [10, 0]])
      expect(edge_map[[:v2, :v3]]).to eq([[10, 0], [10, 10]])
    end
  end
  
  describe '.extract_face_edges' do
    it 'extracts edges from consecutive vertices' do
      vertices = [:v1, :v2, :v3, :v4]
      edges = QuiltPiece.extract_face_edges(vertices)
      
      expect(edges).to eq([
        [:v1, :v2],
        [:v2, :v3],
        [:v3, :v4],
        [:v4, :v1]
      ])
    end
    
    it 'handles triangular faces' do
      vertices = [:v1, :v2, :v3]
      edges = QuiltPiece.extract_face_edges(vertices)
      
      expect(edges).to eq([
        [:v1, :v2],
        [:v2, :v3],
        [:v3, :v1]
      ])
    end
  end
  
  describe '.face_to_svg' do
    it 'generates SVG for a single face' do
      face_geometry = {
        vertices: [:v1, :v2, :v3],
        polylines: [
          [[0, 0], [10, 0]],
          [[10, 0], [5, 10]],
          [[5, 10], [0, 0]]
        ],
        color: ChunkyPNG::Color.rgb(255, 0, 0)
      }
      
      svg = QuiltPiece.face_to_svg(face_geometry)
      
      expect(svg).to include('<?xml version="1.0"')
      expect(svg).to include('<svg')
      expect(svg).to include('<path')
      expect(svg).to include('fill="#ff0000"')
      expect(svg).to include('M 0 0')
      expect(svg).to include('Z')
    end
    
    it 'handles faces without color' do
      face_geometry = {
        vertices: [:v1, :v2, :v3],
        polylines: [
          [[0, 0], [10, 0]],
          [[10, 0], [5, 10]],
          [[5, 10], [0, 0]]
        ],
        color: nil
      }
      
      svg = QuiltPiece.face_to_svg(face_geometry)
      
      expect(svg).to include('fill="#cccccc"') # Default gray
    end
  end
  
  describe '.build_svg_path' do
    it 'creates SVG path data from polylines' do
      polylines = [
        [[0, 0], [10, 0]],
        [[10, 0], [10, 10]],
        [[10, 10], [0, 0]]
      ]
      
      path_data = QuiltPiece.build_svg_path(polylines)
      
      expect(path_data).to start_with('M 0 0')
      expect(path_data).to include('L 10 0')
      expect(path_data).to include('L 10 10')
      expect(path_data).to end_with('Z')
    end
    
    it 'handles empty polylines' do
      path_data = QuiltPiece.build_svg_path([])
      expect(path_data).to eq("")
    end
  end
  
  describe '.color_to_hex' do
    it 'converts ChunkyPNG color to hex' do
      color = ChunkyPNG::Color.rgb(255, 0, 128)
      hex = QuiltPiece.color_to_hex(color)
      expect(hex).to eq("#ff0080")
    end
    
    it 'handles RGB array' do
      hex = QuiltPiece.color_to_hex([255, 0, 128])
      expect(hex).to eq("#ff0080")
    end
    
    it 'passes through hex strings' do
      hex = QuiltPiece.color_to_hex("#ff0080")
      expect(hex).to eq("#ff0080")
    end
    
    it 'returns nil for invalid input' do
      expect(QuiltPiece.color_to_hex(nil)).to be_nil
    end
  end
  
  describe '.all_pieces_to_svg' do
    it 'generates SVG with all faces' do
      graph = {
        vertices: {
          v1: [0, 0],
          v2: [10, 0],
          v3: [10, 10],
          v4: [0, 10]
        },
        edges: [
          [:v1, :v2],
          [:v2, :v3],
          [:v3, :v4],
          [:v4, :v1]
        ],
        faces: {
          0 => { vertices: [:v1, :v2, :v3, :v4], color: ChunkyPNG::Color.rgb(255, 0, 0) }
        }
      }
      
      svg = QuiltPiece.all_pieces_to_svg(graph)
      
      expect(svg).to include('<g id="face_0">')
      expect(svg).to include('fill="#ff0000"')
    end
    
    it 'handles show_labels option' do
      graph = {
        vertices: {
          v1: [0, 0],
          v2: [10, 0],
          v3: [5, 10]
        },
        edges: [[:v1, :v2], [:v2, :v3], [:v3, :v1]],
        faces: {
          0 => { vertices: [:v1, :v2, :v3], color: nil }
        }
      }
      
      svg = QuiltPiece.all_pieces_to_svg(graph, show_labels: true)
      
      expect(svg).to include('<text')
      expect(svg).to include('>0</text>')
    end
  end
  
  describe '.export_pieces_as_svgs' do
    it 'exports individual SVG files for each face' do
      require 'tmpdir'
      
      Dir.mktmpdir do |tmpdir|
        graph = {
          vertices: {
            v1: [0, 0],
            v2: [10, 0],
            v3: [5, 10]
          },
          edges: [[:v1, :v2], [:v2, :v3], [:v3, :v1]],
          faces: {
            0 => { vertices: [:v1, :v2, :v3], color: ChunkyPNG::Color.rgb(255, 0, 0) },
            1 => { vertices: [:v3, :v2, :v1], color: ChunkyPNG::Color.rgb(0, 255, 0) }
          }
        }
        
        exported_files = QuiltPiece.export_pieces_as_svgs(graph, tmpdir)
        
        expect(exported_files.length).to eq(2)
        expect(File.exist?(File.join(tmpdir, 'quilt_piece_0.svg'))).to be true
        expect(File.exist?(File.join(tmpdir, 'quilt_piece_1.svg'))).to be true
        
        # Check content of one file
        content = File.read(File.join(tmpdir, 'quilt_piece_0.svg'))
        expect(content).to include('fill="#ff0000"')
      end
    end
  end
end