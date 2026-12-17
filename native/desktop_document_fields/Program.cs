using System.Security.Cryptography;
using System.Text.Json;
using RussianDocs.DocumentProcessing.Imaging;
using RussianDocs.DocumentProcessing.Inference;
using RussianDocs.DocumentProcessing.Pipeline;

if (args.Length != 1 || !int.TryParse(args[0], out int length) ||
    length is < 1 or > 24 * 1024 * 1024)
{
    return 2;
}

var photo = new byte[length];
try
{
    // The input travels through stdin. The app never needs a temporary photo.
    Console.OpenStandardInput().ReadExactly(photo);
    Environment.SetEnvironmentVariable("RDOCS_MODELS_ROOT", AppContext.BaseDirectory);
    using var image = Io.DecodeRgb(photo);
    try
    {
        using var recognizer = new Recognizer(Device.Cpu, intraOpThreads: 2);
        using var result = new Results { WipeOnDispose = true };
        recognizer.Run(image, result, new RunOptions { Quiet = true });
        var view = Recognizer.BuildViewModel(result, includeDebug: false);
        var fields = view.Fields
            .Select(field => new
            {
                id = field.Name,
                label = field.Display,
                value = (field.Normalized ?? field.Value)?.Trim(),
                needsReview = !result.FieldChecks.TryGetValue(field.Name, out var check) ||
                    check.Status != "verified",
            })
            .Where(field => field.value is { Length: > 0 and <= 4096 })
            .ToList();
        if (view.Address is { } address)
        {
            var text = string.Join(" ", address.Lines.Select(l => l.Text?.Trim())
                .Where(line => !string.IsNullOrEmpty(line)));
            if (text.Length is > 0 and <= 4096)
                fields.Add(new { id = "Address", label = "Адрес регистрации",
                    value = (string?)text, needsReview = true });
        }
        Console.WriteLine(view is { Recognised: true, DocType: not null } && fields.Count > 0
            ? JsonSerializer.Serialize(new { type = view.DocType, fields })
            : "null");
    }
    finally
    {
        image.Zero();
    }
    return 0;
}
catch (Exception error)
{
    Console.Error.WriteLine(error.GetType().Name);
    return 1;
}
finally
{
    CryptographicOperations.ZeroMemory(photo);
}
