import HTTPAPIs
func check<T: HTTPServerRequestHandler>(_ handler: T) { _ = handler }
