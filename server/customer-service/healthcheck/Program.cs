using System.Net;

using var client = new HttpClient
{
    Timeout = TimeSpan.FromSeconds(3)
};

try
{
    using var response = await client.GetAsync("http://127.0.0.1:5002/health/live");

    if (response.StatusCode == HttpStatusCode.OK)
    {
        Console.WriteLine("Customer API is healthy.");
        return 0;
    }

    Console.WriteLine($"Health check failed: HTTP {(int)response.StatusCode}");
    return 1;
}
catch (Exception ex)
{
    Console.WriteLine($"Health check failed: {ex.Message}");
    return 1;
}
