using System.Net;

using var client = new HttpClient
{
    Timeout = TimeSpan.FromSeconds(3)
};

try
{
    using var response = await client.GetAsync("http://127.0.0.1:5004/health/live");
    return response.StatusCode == HttpStatusCode.OK ? 0 : 1;
}
catch
{
    return 1;
}
