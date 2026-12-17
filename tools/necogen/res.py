"""Peças comuns: .res do Win32, PNG, recorte e folha em grade."""
import io
import struct

from PIL import Image

VAO = 2             # px transparentes entre as células (o filtro bilinear não vaza)
LARGURA_MAX = 4096  # folha mais larga que isso quebra em linhas (limite de textura)

# Primeira entrada de todo .res: a entrada vazia que marca o formato de 32 bits.
CABECALHO = b'\0\0\0\0\x20\0\0\0\xff\xff\0\0\xff\xff\0\0' + b'\0' * 16


def entrada_res(nome, dados, tipo=10):
    """Uma entrada de .res (formato Win32). tipo 10 = RT_RCDATA; nome em texto."""
    def ident(v):
        if isinstance(v, int):
            return struct.pack('<HH', 0xFFFF, v)
        return (v.upper() + '\0').encode('utf-16-le')
    cab = ident(tipo) + ident(nome)
    if len(cab) % 4:
        cab += b'\0' * (4 - len(cab) % 4)
    cab += struct.pack('<IHHII', 0, 0x0030, 0x0416, 0, 0)  # versão, flags, pt-BR, versão, caract.
    cab = struct.pack('<II', len(dados), 8 + len(cab)) + cab
    corpo = dados + b'\0' * ((4 - len(dados) % 4) % 4)
    return cab + corpo


def ler_res(caminho):
    """As entradas RCDATA de um .res: {nome: bytes}. (Para conferir uma geração.)"""
    b = open(caminho, 'rb').read()
    out, p = {}, 0
    while p + 8 <= len(b):
        tam, cab = struct.unpack_from('<II', b, p)
        q = p + 8
        if b[q:q + 2] == b'\xff\xff':
            tipo = struct.unpack_from('<H', b, q + 2)[0]
            q += 4
        else:
            fim = b.index(b'\0\0', q)
            while (fim - q) % 2:
                fim = b.index(b'\0\0', fim + 1)
            tipo = b[q:fim].decode('utf-16-le')
            q = fim + 2
        if b[q:q + 2] == b'\xff\xff':
            nome = struct.unpack_from('<H', b, q + 2)[0]
        else:
            fim = q
            while b[fim:fim + 2] != b'\0\0':
                fim += 2
            nome = b[q:fim].decode('utf-16-le')
        dados = b[p + cab:p + cab + tam]
        if tipo == 10:
            out[nome] = dados
        p += cab + tam
        p += (4 - p % 4) % 4
    return out


def png(im):
    s = io.BytesIO()
    im.save(s, 'PNG', optimize=True)
    return s.getvalue()


def recorte(ims):
    """O retângulo que cobre o desenho de todas as imagens."""
    l = t = 10 ** 6
    r = b = -1
    for im in ims:
        bb = im.getbbox()
        if bb:
            l, t, r, b = min(l, bb[0]), min(t, bb[1]), max(r, bb[2]), max(b, bb[3])
    if r < 0:
        return 0, 0, 1, 1
    return l, t, r, b


def folha(cels):
    """Células (já recortadas, mesmo tamanho) numa grade. Devolve (imagem, colunas)."""
    w, h = cels[0].size
    cols = max(1, min(len(cels), LARGURA_MAX // (w + VAO)))
    linhas = (len(cels) + cols - 1) // cols
    f = Image.new('RGBA', (cols * (w + VAO) - VAO, linhas * (h + VAO) - VAO), (0, 0, 0, 0))
    for k, c in enumerate(cels):
        f.paste(c, ((k % cols) * (w + VAO), (k // cols) * (h + VAO)))
    return f, cols


def aditivo(im):
    """Desenho aditivo do jogo (mistura 2) como transparência: o preto some e o brilho vira
    opacidade, o que dá o mesmo resultado sobre um fundo escuro e fica bom no claro."""
    px = im.load()
    out = Image.new('RGBA', im.size, (0, 0, 0, 0))
    po = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            m = max(r, g, b)
            if m and a:
                po[x, y] = (r * 255 // m, g * 255 // m, b * 255 // m, m * a // 255)
    return out
