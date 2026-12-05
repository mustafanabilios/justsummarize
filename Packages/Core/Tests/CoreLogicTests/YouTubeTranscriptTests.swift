import Foundation
import Testing
@testable import CoreLogic

struct YouTubeTranscriptTests {
    private let html = #"""
    <html><script>var ytcfg={"INNERTUBE_API_KEY":"AIzaTestKey_123","INNERTUBE_CLIENT_VERSION":"2.20251201.01.00"};</script>
    <script>var ytInitialPlayerResponse = {"playabilityStatus":{"status":"OK"},"videoDetails":{"title":"A talk {about} \"braces\"","lengthSeconds":"615"},
    "captions":{"playerCaptionsTracklistRenderer":{"captionTracks":[
    {"baseUrl":"https://www.youtube.com/api/timedtext?v=abc&lang=en&kind=asr&fmt=srv3","languageCode":"en","kind":"asr"},
    {"baseUrl":"https://www.youtube.com/api/timedtext?v=abc&lang=ar","languageCode":"ar"},
    {"baseUrl":"https://www.youtube.com/api/timedtext?v=abc&lang=en","languageCode":"en"}]}}};var other = {};</script>
    <script>var ytInitialData = {"engagementPanels":[{"x":{"getTranscriptEndpoint":{"params":"CgtwYXJhbXM%3D"}}}]};</script></html>
    """#

    @Test func readsTheWatchPage() {
        let page = YouTubeTranscript.page(fromHTML: html)
        #expect(page.title == "A talk {about} \"braces\"")
        #expect(page.durationSeconds == 615)
        #expect(page.tracks.count == 3)
        #expect(page.apiKey == "AIzaTestKey_123")
        #expect(page.clientVersion == "2.20251201.01.00")
        #expect(page.transcriptParams == "CgtwYXJhbXM%3D")
        #expect(!page.isLoginRequired)
    }

    @Test func prefersHumanCaptionsInTheReadersLanguage() {
        let tracks = YouTubeTranscript.page(fromHTML: html).tracks
        #expect(YouTubeTranscript.pickTrack(tracks, preferred: "ar-SA")?.languageCode == "ar")
        #expect(YouTubeTranscript.pickTrack(tracks, preferred: "en")?.isAutomatic == false)
        #expect(YouTubeTranscript.pickTrack(tracks, preferred: "fr")?.isAutomatic == false)
    }

    @Test func buildsCaptionURLsOnYouTubeOnly() {
        let track = YouTubeTranscript.Track(baseURL: "https://www.youtube.com/api/timedtext?v=abc&fmt=srv3", languageCode: "en", isAutomatic: false)
        let url = YouTubeTranscript.captionURL(track, format: "json3")?.absoluteString ?? ""
        #expect(url.contains("fmt=json3") && !url.contains("srv3"))
        let evil = YouTubeTranscript.Track(baseURL: "https://evil.example/x", languageCode: "en", isAutomatic: false)
        #expect(YouTubeTranscript.captionURL(evil, format: nil) == nil)
    }

    @Test func readsJSON3() {
        let json = #"{"events":[{"segs":[{"utf8":"Hello"},{"utf8":" world"}]},{"segs":[{"utf8":"\n"}]},{"segs":[{"utf8":"again"}]}]}"#
        #expect(YouTubeTranscript.text(fromJSON3: Data(json.utf8)) == "Hello world again")
    }

    @Test func readsBothXMLFormats() {
        let classic = #"<transcript><text start="0" dur="1">It&amp;#39;s fine</text><text start="1">&lt;b&gt; &quot;ok&quot;</text></transcript>"#
        #expect(YouTubeTranscript.text(fromXML: classic) == "It's fine <b> \"ok\"")
        let srv3 = #"<timedtext><body><p t="0" d="1"><s>Hi</s><s> there</s></p><p t="2">&#1605;&#x631;</p></body></timedtext>"#
        #expect(YouTubeTranscript.text(fromXML: srv3) == "Hi there مر")
    }

    @Test func readsTheTranscriptPanel() {
        let json = #"""
        {"actions":[{"updateEngagementPanelAction":{"content":{"transcriptRenderer":{"content":{"transcriptSearchPanelRenderer":{"body":{"transcriptSegmentListRenderer":{"initialSegments":[
        {"transcriptSegmentRenderer":{"snippet":{"runs":[{"text":"First line"}]}}},
        {"transcriptSectionHeaderRenderer":{"title":"Chapter"}},
        {"transcriptSegmentRenderer":{"snippet":{"runs":[{"text":"Second"},{"text":" line"}]}}}]}}}}}}}}]}
        """#
        #expect(YouTubeTranscript.text(fromTranscriptResponse: Data(json.utf8)) == "First line Second line")
        let old = #"{"cueGroups":[{"transcriptCueGroupRenderer":{"cues":[{"transcriptCueRenderer":{"cue":{"simpleText":"Old style"}}}]}}]}"#
        #expect(YouTubeTranscript.text(fromTranscriptResponse: Data(old.utf8)) == "Old style")
    }

    @Test func requestBodiesAreJSON() throws {
        let body = YouTubeTranscript.transcriptRequestBody(params: "abc", clientVersion: nil, language: "ar")
        let object = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(object["params"] as? String == "abc")
        let player = YouTubeTranscript.playerRequestBody(videoID: "dQw4w9WgXcQ", language: "en")
        #expect(String(decoding: player, as: UTF8.self).contains("ANDROID"))
    }
}
