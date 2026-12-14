using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using StoreSyncFront.Services;

namespace StoreSyncFront.Views;

public partial class ChangePasswordDialog : Window
{
    public ChangePasswordDialog()
    {
        InitializeComponent();
        Opened += (_, _) => NewPasswordBox.Focus();
    }

    private void ConfirmButton_Click(object? sender, RoutedEventArgs e) => TryConfirm();

    private void PasswordBox_KeyDown(object? sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter) TryConfirm();
    }

    private void TryConfirm()
    {
        var nova = NewPasswordBox.Text ?? string.Empty;
        var confirma = ConfirmPasswordBox.Text ?? string.Empty;

        var problemaSenha = SharedModels.SenhaPolitica.Validar(nova);
        if (problemaSenha != null)
        {
            SnackBarService.SendWarning(problemaSenha);
            return;
        }

        if (nova != confirma)
        {
            SnackBarService.SendWarning("A senha e a confirmação não coincidem.");
            return;
        }

        Close(nova);
    }
}
