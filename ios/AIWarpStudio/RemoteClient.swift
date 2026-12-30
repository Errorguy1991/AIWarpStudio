import Foundation

struct ServerHealth: Decodable {
    let ok: Bool
    let gpu: String
    let providers: [String]
    let models_installed: [String]
}

struct RemoteJobPoll: Decodable {
    let job_id: String
    let status: String
    let stage: String
    let processed_frames: Int?
    let total_frames: Int?
    let fps: Double?
    let eta_seconds: Int?
    let width: Int?
    let height: Int?
    let size_bytes: Int64?
    let error: String?
}

enum RemoteClient {
    private static func base(_ url: String) -> String {
        url.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    static func checkHealth(serverURL: String) async throws -> ServerHealth {
        guard let url = URL(string: "\(base(serverURL))/health") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url, timeoutInterval: 6)
        req.httpMethod = "GET"
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(ServerHealth.self, from: data)
    }

    static func submitFaceSwapJob(
        serverURL: String,
        videoURL: URL,
        sourceURLs: [URL],
        configJSON: String
    ) async throws -> String {
        guard let url = URL(string: "\(base(serverURL))/jobs") else { throw URLError(.badURL) }
        let boundary = "----AIWarpBoundary\(UUID().uuidString)"
        var req = URLRequest(url: url, timeoutInterval: 180)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let tempFile = FileManager.default.temporaryDirectory.appendingPathComponent("upload_\(UUID().uuidString).multipart")
        FileManager.default.createFile(atPath: tempFile.path, contents: nil)
        let handle = try FileHandle(forWritingTo: tempFile)

        func writeStr(_ s: String) {
            if let d = s.data(using: .utf8) { handle.write(d) }
        }

        writeStr("--\(boundary)\r\n")
        writeStr("Content-Disposition: form-data; name=\"config_json\"\r\n")
        writeStr("Content-Type: text/plain; charset=UTF-8\r\n\r\n")
        writeStr("\(configJSON)\r\n")

        writeStr("--\(boundary)\r\n")
        writeStr("Content-Disposition: form-data; name=\"video\"; filename=\"input.mp4\"\r\n")
        writeStr("Content-Type: video/mp4\r\n\r\n")
        let videoData = try Data(contentsOf: videoURL, options: .mappedIfSafe)
        handle.write(videoData)
        writeStr("\r\n")

        for (idx, sURL) in sourceURLs.enumerated() {
            writeStr("--\(boundary)\r\n")
            writeStr("Content-Disposition: form-data; name=\"sources\"; filename=\"source_\(idx).jpg\"\r\n")
            writeStr("Content-Type: image/jpeg\r\n\r\n")
            let sData = try Data(contentsOf: sURL, options: .mappedIfSafe)
            handle.write(sData)
            writeStr("\r\n")
        }
        writeStr("--\(boundary)--\r\n")
        try handle.close()
        defer { try? FileManager.default.removeItem(at: tempFile) }

        let (data, resp) = try await URLSession.shared.upload(for: req, fromFile: tempFile)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "Upload failed"
            throw NSError(domain: "AIWarp", code: (resp as? HTTPURLResponse)?.statusCode ?? -1, userInfo: [NSLocalizedDescriptionKey: msg])
        }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let jobId = json?["job_id"] as? String else {
            throw NSError(domain: "AIWarp", code: -1, userInfo: [NSLocalizedDescriptionKey: "Missing job_id"])
        }
        return jobId
    }

    static func submitEditJob(
        serverURL: String,
        mediaURL: URL,
        isVideo: Bool,
        configJSON: String
    ) async throws -> String {
        guard let url = URL(string: "\(base(serverURL))/edit-jobs") else { throw URLError(.badURL) }
        let boundary = "----AIWarpEditBoundary\(UUID().uuidString)"
        var req = URLRequest(url: url, timeoutInterval: 180)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let tempFile = FileManager.default.temporaryDirectory.appendingPathComponent("edit_\(UUID().uuidString).multipart")
        FileManager.default.createFile(atPath: tempFile.path, contents: nil)
        let handle = try FileHandle(forWritingTo: tempFile)

        func writeStr(_ s: String) {
            if let d = s.data(using: .utf8) { handle.write(d) }
        }

        writeStr("--\(boundary)\r\n")
        writeStr("Content-Disposition: form-data; name=\"config_json\"\r\n")
        writeStr("Content-Type: text/plain; charset=UTF-8\r\n\r\n")
        writeStr("\(configJSON)\r\n")

        let filename = isVideo ? "input.mp4" : "input.jpg"
        let mime = isVideo ? "video/mp4" : "image/jpeg"
        writeStr("--\(boundary)\r\n")
        writeStr("Content-Disposition: form-data; name=\"media\"; filename=\"\(filename)\"\r\n")
        writeStr("Content-Type: \(mime)\r\n\r\n")
        let mData = try Data(contentsOf: mediaURL, options: .mappedIfSafe)
        handle.write(mData)
        writeStr("\r\n--\(boundary)--\r\n")
        try handle.close()
        defer { try? FileManager.default.removeItem(at: tempFile) }

        let (data, resp) = try await URLSession.shared.upload(for: req, fromFile: tempFile)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "Upload failed"
            throw NSError(domain: "AIWarp", code: (resp as? HTTPURLResponse)?.statusCode ?? -1, userInfo: [NSLocalizedDescriptionKey: msg])
        }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let jobId = json?["job_id"] as? String else {
            throw NSError(domain: "AIWarp", code: -1, userInfo: [NSLocalizedDescriptionKey: "Missing job_id"])
        }
        return jobId
    }

    static func pollJob(serverURL: String, jobId: String) async throws -> RemoteJobPoll {
        guard let url = URL(string: "\(base(serverURL))/jobs/\(jobId)") else { throw URLError(.badURL) }
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.httpMethod = "GET"
        let (data, _) = try await URLSession.shared.data(for: req)
        return try JSONDecoder().decode(RemoteJobPoll.self, from: data)
    }

    static func cancelJob(serverURL: String, jobId: String) async {
        guard let url = URL(string: "\(base(serverURL))/jobs/\(jobId)/cancel") else { return }
        var req = URLRequest(url: url, timeoutInterval: 5)
        req.httpMethod = "POST"
        _ = try? await URLSession.shared.data(for: req)
    }

    static func downloadResult(serverURL: String, jobId: String, destURL: URL) async throws {
        guard let url = URL(string: "\(base(serverURL))/jobs/\(jobId)/download") else { throw URLError(.badURL) }
        let (tmpURL, resp) = try await URLSession.shared.download(from: url)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        if FileManager.default.fileExists(atPath: destURL.path) {
            try FileManager.default.removeItem(at: destURL)
        }
        try FileManager.default.moveItem(at: tmpURL, to: destURL)
    }
}
