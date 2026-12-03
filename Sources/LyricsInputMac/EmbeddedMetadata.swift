import AVFoundation
import Foundation

/// Title, artist, and artwork embedded in an audio file.
public enum EmbeddedMetadata {
    /// Reads the common metadata first and fills any missing field from the container's full metadata, because
    /// formats such as FLAC (Vorbis comments) expose no common metadata.
    public static func read(_ url: URL) async -> (title: String?, artist: String?, artwork: Data?) {
        let asset = AVURLAsset(url: url)
        let common = (try? await asset.load(.commonMetadata)) ?? []
        var full: [AVMetadataItem]?
        func items(_ useFull: Bool) async -> [AVMetadataItem] {
            guard useFull else { return common }
            if full == nil { full = (try? await asset.load(.metadata)) ?? [] }
            return full ?? []
        }
        func first(_ id: AVMetadataIdentifier, _ useFull: Bool) async -> AVMetadataItem? {
            AVMetadataItem.metadataItems(from: await items(useFull), filteredByIdentifier: id).first
        }
        func text(_ id: AVMetadataIdentifier) async -> String? {
            for useFull in [false, true] {
                let value = (try? await first(id, useFull)?.load(.stringValue)) ?? nil
                let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if !trimmed.isEmpty { return trimmed }
            }
            return nil
        }
        var artwork: Data?
        for useFull in [false, true] where artwork == nil {
            artwork = (try? await first(.commonIdentifierArtwork, useFull)?.load(.dataValue)) ?? nil
        }
        return (await text(.commonIdentifierTitle), await text(.commonIdentifierArtist), artwork)
    }
}
