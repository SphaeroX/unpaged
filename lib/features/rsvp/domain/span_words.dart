/// Short, common words (2 to 6 letters) for measuring the visual span:
/// shown briefly in groups, so the reader's knowledge of words helps as
/// it does when reading. Written for this app, no outside word list.
library;

/// German words.
const spanWordsDe = [
  // 2 letters (16)
  'ab', 'am', 'an', 'da', 'du', 'er', 'es', 'im', 'in', 'ja', 'ob', 'so', 'um',
  'wo', 'zu', 'je',
  // 3 letters (50)
  'als', 'auf', 'aus', 'bei', 'bis', 'das', 'dem', 'den', 'der', 'die', 'ein',
  'gut', 'hat', 'hin', 'ich', 'ihr', 'ist', 'mal', 'man', 'mit', 'neu', 'nie',
  'nun', 'oft', 'rot', 'See', 'Tag', 'tun', 'und', 'uns', 'von', 'war', 'was',
  'weg', 'wer', 'wie', 'wir', 'zum', 'zur', 'alt', 'Ort', 'Ohr', 'Arm', 'Bus',
  'Eis', 'Hut', 'Tee', 'Weg', 'Zug', 'Not',
  // 4 letters (61)
  'aber', 'alle', 'also', 'auch', 'bald', 'Baum', 'Berg', 'Bild', 'Brot',
  'dann', 'dass', 'denn', 'dort', 'Dorf', 'eine', 'Feld', 'Fest', 'frei',
  'früh', 'ganz', 'gern', 'hier', 'Haus', 'Hand', 'Hund', 'Kind', 'klar',
  'kalt', 'Kopf', 'lang', 'laut', 'Luft', 'Meer', 'mehr', 'nach', 'nein',
  'noch', 'oben', 'oder', 'Rand', 'rund', 'sehr', 'sich', 'sind', 'Teil',
  'über', 'viel', 'voll', 'wann', 'warm', 'Welt', 'Wind', 'Wort', 'Zeit',
  'Ziel', 'Dach', 'Erde', 'Frau', 'groß', 'weiß', 'Gruß',
  // 5 letters (47)
  'Abend', 'Apfel', 'Blatt', 'Blick', 'Brief', 'danke', 'durch', 'Farbe',
  'Fluss', 'Frage', 'Glück', 'heute', 'immer', 'jetzt', 'Katze', 'klein',
  'Kraft', 'Licht', 'Linie', 'Liste', 'Markt', 'Musik', 'nicht', 'Nacht',
  'neben', 'Platz', 'Regen', 'ruhig', 'sagen', 'schon', 'schön', 'Seite',
  'Sonne', 'Spiel', 'Stadt', 'Stein', 'Stuhl', 'Tisch', 'unter', 'Vogel',
  'warum', 'weich', 'Wiese', 'Woche', 'Zunge', 'Reise', 'Vater',
  // 6 letters (36)
  'Anfang', 'bisher', 'Blumen', 'Bruder', 'Garten', 'Gruppe', 'häufig',
  'Himmel', 'Inhalt', 'Kirche', 'kommen', 'lachen', 'leicht', 'lernen',
  'Morgen', 'Mutter', 'Nummer', 'Papier', 'Person', 'Schule', 'Sommer',
  'später', 'Straße', 'Stunde', 'sofort', 'Tasche', 'wieder', 'Winter',
  'wissen', 'Wasser', 'Zimmer', 'Zucker', 'bitten', 'fahren', 'finden',
  'Freund',
];

/// English words.
const spanWordsEn = [
  // 2 letters (24)
  'am', 'an', 'as', 'at', 'be', 'by', 'do', 'go', 'he', 'if', 'in', 'is', 'it',
  'me', 'my', 'no', 'of', 'on', 'or', 'so', 'to', 'up', 'us', 'we',
  // 3 letters (59)
  'and', 'are', 'big', 'box', 'boy', 'but', 'can', 'car', 'cat', 'day', 'dog',
  'end', 'eye', 'far', 'few', 'for', 'fun', 'get', 'had', 'has', 'her', 'him',
  'his', 'hot', 'how', 'its', 'let', 'man', 'may', 'new', 'not', 'now', 'old',
  'one', 'our', 'out', 'own', 'put', 'red', 'run', 'saw', 'say', 'see', 'sea',
  'she', 'sit', 'sun', 'ten', 'the', 'top', 'two', 'use', 'was', 'way', 'who',
  'why', 'yes', 'yet', 'you',
  // 4 letters (104)
  'also', 'back', 'ball', 'best', 'bird', 'blue', 'book', 'both', 'call',
  'city', 'cold', 'come', 'dark', 'door', 'down', 'each', 'east', 'fact',
  'fall', 'farm', 'fast', 'feel', 'fire', 'fish', 'food', 'free', 'from',
  'give', 'good', 'hand', 'have', 'here', 'high', 'home', 'hope', 'idea',
  'just', 'keep', 'kind', 'land', 'last', 'life', 'line', 'live', 'long',
  'look', 'made', 'make', 'many', 'more', 'most', 'move', 'much', 'name',
  'near', 'need', 'next', 'nice', 'only', 'open', 'over', 'part', 'play',
  'rain', 'read', 'real', 'road', 'room', 'same', 'ship', 'show', 'side',
  'sing', 'slow', 'some', 'soon', 'star', 'stop', 'such', 'take', 'talk',
  'tell', 'than', 'that', 'them', 'then', 'they', 'this', 'time', 'tree',
  'true', 'turn', 'very', 'walk', 'want', 'warm', 'week', 'well', 'what',
  'when', 'wind', 'word', 'work', 'year',
  // 5 letters (68)
  'about', 'after', 'again', 'below', 'black', 'bread', 'bring', 'chair',
  'child', 'clean', 'clear', 'close', 'cloud', 'color', 'could', 'earth',
  'every', 'field', 'first', 'floor', 'found', 'front', 'glass', 'green',
  'group', 'happy', 'heart', 'horse', 'house', 'large', 'laugh', 'learn',
  'light', 'money', 'month', 'mouth', 'music', 'never', 'night', 'often',
  'order', 'other', 'paper', 'party', 'place', 'plant', 'point', 'quiet',
  'river', 'round', 'short', 'small', 'sound', 'south', 'stone', 'story',
  'table', 'think', 'three', 'today', 'under', 'water', 'where', 'which',
  'white', 'world', 'write', 'young',
  // 6 letters (36)
  'across', 'almost', 'always', 'animal', 'answer', 'before', 'better',
  'bridge', 'change', 'circle', 'corner', 'family', 'father', 'finger',
  'flower', 'follow', 'forest', 'friend', 'garden', 'ground', 'little',
  'market', 'mother', 'number', 'people', 'person', 'pretty', 'school',
  'second', 'simple', 'summer', 'travel', 'window', 'winter', 'wonder',
  'yellow',
];
