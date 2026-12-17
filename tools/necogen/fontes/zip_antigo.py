"""Fonte: o zip das primeiras animações (Sprites/Neco Arc Sprites.zip), quadros 256x256."""
import io
import zipfile

from PIL import Image


class FonteZip:
    def __init__(self, caminho, ancora):
        self.z = zipfile.ZipFile(caminho)
        self.ancora = ancora  # (x, y) dos pés no quadro

    def quadros(self, prefixo, idx):
        """idx = posição na lista ordenada dos arquivos da animação (a numeração no zip tem buracos)."""
        nomes = sorted(n for n in self.z.namelist()
                       if n.startswith(f'neco/{prefixo}_') and n.count('/') == 1 and n.endswith('.png'))
        return [Image.open(io.BytesIO(self.z.read(nomes[i]))).convert('RGBA') for i in idx]

    def anim(self, prefixo, idx, ms, repete, sons=None):
        """Uma passada por quadro, todos com o mesmo tempo; sem sons."""
        ims = self.quadros(prefixo, idx)
        passos = list(range(len(ims)))
        return ims, passos, [ms] * len(ims), (0 if repete else -1), repete, '', self.ancora
