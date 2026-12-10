@main struct Harness {
    static func main() {
        let cases: [([String], HTTPResponseMediaType?)] = [
            (["application/json"], .json), (["APPLICATION/JSON ; charset=utf-8"], .json),
            (["\ttext/event-stream; charset=\"UTF-8\"\t"], .eventStream),
            (["application/json; x=\"a,b;c\\\"d\""], .json),
            (["application/json;;"], .json), ([], nil),
            (["application/json", "application/json"], nil),
            (["application/json", "text/event-stream"], nil),
            (["application/jsonp"], nil), (["text/event-streaming"], nil),
            (["application /json"], nil), (["application/json,text/event-stream"], nil),
            (["application/json; charset=utf-8,text/event-stream"], nil),
            (["application/json; bad"], nil), (["application/json; charset="], nil),
            (["application/json; x=\"unterminated"], nil),
            (["application/json; x=\"a\r\nb\""], nil), (["application/json; x=\"a\\\u{7f}\""], nil),
            (["application/json; x =y"], nil), (["application/json\n"], nil),
            (["application/json; x=\"é\""], .json), (["application/json; x=\"\""], .json)
        ]
        for (headers, expected) in cases { precondition(HTTPResponseMediaType.classify(headers) == expected, "\(headers)") }
        print("HTTP_MEDIA_TYPE_CONTROLS=\(cases.count) PASS")
    }
}
