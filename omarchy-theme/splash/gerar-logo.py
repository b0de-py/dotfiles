#!/usr/bin/env python3
"""Gera o splash/Logo.qml (senha do disco, login e tela final) a partir da logo.

A imagem de boot só recebe os arquivos .qml, então a logo vai desenhada em
vetor, com os mesmos módulos que o Logo.qml do Omarchy já usa (QtQuick e
QtQuick.Shapes). Precisa do ImageMagick; só é preciso rodar de novo se a
logo-bode.png mudar:

    python3 omarchy-theme/splash/gerar-logo.py
"""
import pathlib
import subprocess

HERE = pathlib.Path(__file__).resolve().parent
LOGO = HERE.parent / "logo-bode.png"
# Cada camada cobre o que na logo é mais claro que o corte (0 a 1) e é pintada
# com essa fração da cor. Juntas elas guardam o sombreado e as bordas suaves.
LAYERS = [(0.10, 0.45), (0.28, 0.75), (0.48, 1.0)]


def load():
    """Intensidade (0 a 1) de cada pixel sobre preto, com 1 px de borda vazia."""
    raw = subprocess.run(
        ["magick", str(LOGO), "-background", "none", "-trim", "+repage",
         "-background", "black", "-alpha", "remove", "-alpha", "off",
         "-bordercolor", "black", "-border", "1", "-depth", "8", "ppm:-"],
        check=True, capture_output=True).stdout
    magic, width, height, depth = raw.split(maxsplit=4)[:4]
    assert magic == b"P6" and depth == b"255"
    width, height = int(width), int(height)
    data = raw[-width * height * 3:]

    def intensity(i):
        top, low = max(data[i:i + 3]), min(data[i:i + 3])
        # O contorno das letras é branco: sai mais escuro que o amarelo, para
        # não se misturar com elas.
        return min(1.0, top / 250 * (0.35 + 0.65 * (top - low) / top)) if top else 0.0

    return width, height, [
        [intensity((y * width + x) * 3) for x in range(width)] for y in range(height)]


def contours(width, height, px, cut):
    """Marching squares: contornos fechados, com o cruzamento interpolado."""
    def cross(a, b):
        (ax, ay), (bx, by) = a, b
        t = (cut - px[ay][ax]) / (px[by][bx] - px[ay][ax])
        return ax + (bx - ax) * t, ay + (by - ay) * t

    following = {}
    points = {}
    for y in range(height - 1):
        for x in range(width - 1):
            corners = [(x, y), (x + 1, y), (x + 1, y + 1), (x, y + 1)]
            inside = [px[cy][cx] > cut for cx, cy in corners]
            if all(inside) or not any(inside):
                continue
            enter, leave = [], []
            for i in range(4):
                a, b = corners[i], corners[(i + 1) % 4]
                if inside[i] == inside[(i + 1) % 4]:
                    continue
                edge = (min(a, b), max(a, b))
                points[edge] = cross(*edge)
                (leave if inside[i] else enter).append((i, edge))
            for i, edge in leave:
                # Liga à entrada anterior no sentido do giro: nos cantos em
                # diagonal, os dois lados ficam separados.
                following[edge] = min(enter, key=lambda e: (i - e[0]) % 4)[1]
    while following:
        start, edge = following.popitem()
        loop = [points[start]]
        while edge != start:
            loop.append(points[edge])
            edge = following.pop(edge)
        yield loop


def simplify(loop, tolerance=0.12):
    """Tira os pontos que quase não desviam da reta entre os vizinhos."""
    def far(points):
        (ax, ay), (bx, by) = points[0], points[-1]
        dx, dy = bx - ax, by - ay
        size = (dx * dx + dy * dy) ** 0.5 or 1.0
        return max(((abs((x - ax) * dy - (y - ay) * dx) / size, i)
                    for i, (x, y) in enumerate(points[1:-1], 1)), default=(0, 0))

    def reduce(points):
        distance, i = far(points)
        if distance <= tolerance:
            return [points[0], points[-1]]
        return reduce(points[:i + 1])[:-1] + reduce(points[i:])

    half = len(loop) // 2
    return reduce(loop[:half + 1])[:-1] + reduce(loop[half:] + loop[:1])[:-1]


def path(loops):
    out = []
    for loop in loops:
        # Em décimos de pixel, relativo ao ponto anterior: fica bem menor.
        spots = [(round(x * 10), round(y * 10)) for x, y in loop]
        spots = [p for i, p in enumerate(spots) if p != spots[i - 1]]
        if len(spots) < 3:
            continue
        steps = [f"{x - px} {y - py}" for (px, py), (x, y) in zip(spots, spots[1:])]
        out.append(f"M{spots[0][0]} {spots[0][1]}l{' '.join(steps)}z")
    return "".join(out).replace(" -", "-")


def main():
    width, height, px = load()
    layers = ",\n".join(
        f'    {{ shade: {shade}, path: "{path(map(simplify, contours(width, height, px, cut)))}" }}'
        for cut, shade in LAYERS)
    template = (HERE / "Logo.qml.in").read_text()
    (HERE / "Logo.qml").write_text(
        template.replace("@WIDTH@", str((width - 1) * 10))
        .replace("@HEIGHT@", str((height - 1) * 10)).replace("@LAYERS@", layers))


main()
