# SPDX-License-Identifier: AGPL-3.0-or-later
class_name DepthOrder
extends RefCounted
## Ordine di profondità del disegno isometrico: chi sta più avanti (x + y più
## grande, cioè più in basso sullo schermo) si disegna dopo ed è sopra.
##
## Il terreno è disegnato un pezzo (chunk) per volta, quindi l'ordine più fine
## che si può ottenere è quello dei chunk. Per questo ci sono quattro strati
## dentro ogni chunk, sempre nello stesso ordine:
##   0. terreno (le mesh del `TerrainRenderer`),
##   1. piante commestibili (la mesh delle piante del `TerrainRenderer`),
##   2. villaggio (case, piazza, magazzino: `VillageRenderer`),
##   3. persone (`PeopleRenderer`).
## Così una persona non finisce mai davanti al terreno di un chunk più vicino
## allo spettatore (per esempio davanti a una collina che le sta davanti), e
## nemmeno davanti alle case di un chunk più avanti.
##
## Solo funzioni statiche e pure.

## Strati disegnabili sopra ogni chunk, nello stesso ordine.
const LAYERS_PER_CHUNK: int = 4
const TERRAIN: int = 0
const PLANTS: int = 1
const VILLAGE: int = 2
const PEOPLE: int = 3

## Indice di profondità di una casella: chi ha `depth_key` più grande sta davanti.
static func depth_key(x: float, y: float) -> float:
	return x + y

## `z_index` dello strato `layer` del chunk `chunk`, sapendo quanti chunk ha un
## lato della mappa. I chunk più lontani (x + y piccolo) restano sotto; il
## risultato non dipende dall'ordine di creazione dei nodi.
static func z_for(chunk: int, chunks_per_side: int, layer: int) -> int:
	if chunks_per_side <= 0 or chunk < 0:
		return layer
	var chunk_x: int = chunk % chunks_per_side
	var chunk_y: int = chunk / chunks_per_side
	return (chunk_x + chunk_y) * LAYERS_PER_CHUNK + clampi(layer, 0, LAYERS_PER_CHUNK - 1)
