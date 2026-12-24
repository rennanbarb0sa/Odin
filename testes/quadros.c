/* Janela que desenha a uns 100 quadros por segundo no processador (WARP), para testar o medidor de FPS sem placa de video */
#define COBJMACROS
#include <windows.h>
#include <initguid.h>
#include <d3d11.h>
int WINAPI WinMain(HINSTANCE h, HINSTANCE p, LPSTR c, int n) {
    WNDCLASSA w = {0}; w.lpfnWndProc = DefWindowProcA; w.hInstance = h; w.lpszClassName = "q"; RegisterClassA(&w);
    HWND j = CreateWindowA("q", "Jogo de teste", WS_OVERLAPPEDWINDOW | WS_VISIBLE, 900, 500, 400, 300, 0, 0, h, 0);
    DXGI_SWAP_CHAIN_DESC d = {0}; d.BufferCount = 2; d.BufferDesc.Format = DXGI_FORMAT_R8G8B8A8_UNORM; d.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT; d.OutputWindow = j; d.SampleDesc.Count = 1; d.Windowed = TRUE; d.SwapEffect = DXGI_SWAP_EFFECT_DISCARD;
    IDXGISwapChain *s = 0; ID3D11Device *v = 0; ID3D11DeviceContext *x = 0;
    if (FAILED(D3D11CreateDeviceAndSwapChain(0, D3D_DRIVER_TYPE_WARP, 0, 0, 0, 0, D3D11_SDK_VERSION, &d, &s, &v, 0, &x))) return 3;
    timeBeginPeriod(1);
    for (;;) { MSG m; while (PeekMessageA(&m, 0, 0, 0, PM_REMOVE)) { if (m.message == WM_QUIT) return 0; DispatchMessageA(&m); } IDXGISwapChain_Present(s, 0, 0); Sleep(9); }
}
