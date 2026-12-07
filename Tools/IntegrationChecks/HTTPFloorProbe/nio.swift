import NIOCore
import NIOPosix
import NIOHTTP1
func check(_ listener: ServerBootstrap, _ pipeline: ChannelPipeline, _ request: HTTPServerRequestPart) -> EventLoopFuture<Channel> {
    _ = pipeline.configureHTTPServerPipeline()
    _ = request
    return listener.bind(host: "127.0.0.1", port: 0)
}
