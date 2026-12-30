"""Limanlarin gorunumu. 'ana' oyunla gelir; digerleri indirilen paketlerdir.

renk: harita.py icindeki renk kodu -> o limandaki karsiligi.
tepe: guneydeki sirtin yuksekligi; kar: bu yukseklikten sonrasi beyaz (None: kar yok).
"""
TEMA = {
    'ana': {
        'renk': {}, 'agac': 'orman', 'sehir': 'mahalle', 'tepe': 40.0, 'kar': None, 'tepe_agac': 1100, 'yamac_ev': 150, 'adalar': [],
    },
    'mercan': {
        'renk': {
            '8f9a58': '86a552', 'e3c795': 'f6e6c4', 'b9a477': 'cfe0c0', 'aca291': 'b9ada0', 'cbbda5': 'dccdb4', 'c4b9a5': 'd9cbb5',
            '8d9a52': '5f9442', '66803f': '3f7f3a', 'b59c76': 'b9835a',
            'c9c4b8': '2f9c95', 'bdb7ab': 'e9793f', 'd2cdc2': 'f2efe6', 'c6c1b5': '2f9c95', 'd3cdc0': 'e9793f', 'cfc9bc': 'f2efe6', 'b8b3a8': '2f9c95', 'b9c3c4': 'e9793f',
            'eee8db': 'ffffff', 'e9e2d3': 'fbe9d8', 'f0e7d6': 'e6f2f2',
        },
        'yon': 135, 'agac': 'palmiye', 'sehir': 'gokdelen', 'tepe': 74.0, 'kar': None, 'tepe_agac': 1150, 'yamac_ev': 130,
        'adalar': [(410, -520, 46), (-430, -520, 34), (16, -700, 26)],
    },
    'fiyort': {
        'renk': {
            '8f9a58': 'a3ab96', 'e3c795': 'a9a79f', 'b9a477': '7f8a8a', 'aca291': '9ea1a2', 'cbbda5': 'c3c2bc', 'c4b9a5': 'bdbdb8',
            '8d9a52': '76866a', '66803f': '3f5e4c', 'b59c76': '80807e',
            'c9c4b8': '8c3b34', 'bdb7ab': '34506b', 'd2cdc2': '8c3b34', 'c6c1b5': '34506b', 'd3cdc0': '8c3b34', 'cfc9bc': '34506b', 'b8b3a8': '8c3b34', 'b9c3c4': '34506b',
        },
        'yon': 225, 'agac': 'cam', 'sehir': 'ahsap', 'tepe': 205.0, 'kar': 62.0, 'tepe_agac': 1000, 'yamac_ev': 70,
        'adalar': [(400, -500, 34), (440, -580, 24), (-420, -540, 30), (12, -690, 20)],
    },
    'altinkum': {
        'renk': {
            '8f9a58': 'dcb87e', 'e3c795': 'efd5a2', 'b9a477': 'd9b07a', 'aca291': 'c9b492', 'cbbda5': 'e2cba4', 'c4b9a5': 'dcc7a4',
            '8d9a52': 'dfb271', '66803f': '8f9455', 'b59c76': 'b9804c',
            'c9c4b8': 'e8dcc4', 'bdb7ab': '2f7f8c', 'd2cdc2': 'f4ead6', 'c6c1b5': 'c98a4b', 'd3cdc0': 'e8dcc4', 'cfc9bc': 'f4ead6', 'b8b3a8': '2f7f8c', 'b9c3c4': 'c98a4b',
            'eee8db': 'fbf1dc', 'e9e2d3': 'f0dcb8', 'f0e7d6': 'f7e7c8',
        },
        'agac': 'palmiye', 'sehir': 'gokdelen', 'tepe': 52.0, 'kar': None, 'tepe_agac': 130, 'yamac_ev': 60, 'adalar': [],
    },
}
