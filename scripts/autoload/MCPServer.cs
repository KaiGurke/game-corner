using Godot;
using System;
using System.IO;
using System.Net;
using System.Text;

public class McpServer : Node
{
    private HttpListener listener;
    private string baseUrl = "http://localhost:8080/";

    public override void _Ready()
    {
        listener = new HttpListener();
        listener.Prefixes.Add(baseUrl);
        listener.Start();
        GD.Print("MCP Server started at " + baseUrl);

        // Start listening for requests
        Task.Run(() => ListenForRequests());
    }

    private async void ListenForRequests()
    {
        while (true)
        {
            var context = await listener.GetContextAsync();
            Task.Run(() => HandleRequest(context));
        }
    }

    private void HandleRequest(HttpListenerContext context)
    {
        var request = context.Request;
        var response = context.Response;

        try
        {
            if (request.Url.PathAndQuery == "/files")
            {
                // List all .gd and .cs files in the project directory
                var projectDir = ProjectSettings.GlobalConfigPath;
                var files = Directory.GetFiles(projectDir, "*.*", SearchOption.AllDirectories)
                    .Where(f => f.EndsWith(".gd") || f.EndsWith(".cs"))
                    .Select(f => f.Replace(projectDir, ""))
                    .ToList();
                var jsonResponse = JsonConvert.SerializeObject(files);
                WriteResponse(response, jsonResponse, HttpStatusCode.OK);
            }
            else if (request.Url.PathAndQuery.StartsWith("/read?file="))
            {
                // Read the content of a specific file
                var filePath = request.Url.Query.Substring(6); // Extract file path
                var fullPath = Path.Combine(ProjectSettings.GlobalConfigPath, filePath);
                if (File.Exists(fullPath))
                {
                    var content = File.ReadAllText(fullPath);
                    WriteResponse(response, content, HttpStatusCode.OK);
                }
                else
                {
                    WriteResponse(response, "File not found", HttpStatusCode.NotFound);
                }
            }
            else if (request.Url.PathAndQuery.StartsWith("/write?file="))
            {
                // Write content to a specific file
                var filePath = request.Url.Query.Substring(6); // Extract file path
                var content = request.InputStream.ReadAsString();
                var fullPath = Path.Combine(ProjectSettings.GlobalConfigPath, filePath);
                File.WriteAllText(fullPath, content);
                WriteResponse(response, "File written successfully", HttpStatusCode.OK);
            }
            else
            {
                WriteResponse(response, "Not Found", HttpStatusCode.NotFound);
            }
        }
        catch (Exception ex)
        {
            WriteResponse(response, $"Error: {ex.Message}", HttpStatusCode.InternalServerError);
        }
    }

    private void WriteResponse(HttpListenerResponse response, string content, HttpStatusCode status)
    {
        var buffer = Encoding.UTF8.GetBytes(content);
        response.ContentLength64 = buffer.Length;
        response.StatusCode = (int)status;
        response.ContentType = "text/plain";
        response.OutputStream.Write(buffer, 0, buffer.Length);
        response.OutputStream.Close();
    }
}