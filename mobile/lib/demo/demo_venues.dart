import 'package:soldout/demo/demo_venue.dart';

/// Everything here is made up: no street of these leads to one of these places.
abstract final class DemoVenues {
  static const arenaRecife = DemoVenue(
    name: 'Arena Recife',
    city: 'Recife',
    address: 'Av. do Cais, 500',
    sectors: [
      DemoSector('Camarote', rows: 2, seatsPerRow: 10),
      DemoSector('Cadeira Inferior', rows: 10, seatsPerRow: 18),
      DemoSector('Cadeira Superior', rows: 14, seatsPerRow: 24),
    ],
  );
  static const teatroDaEsquina = DemoVenue(
    name: 'Teatro da Esquina',
    city: 'Recife',
    address: 'Rua da Esquina, 12',
    sectors: [
      DemoSector('Plateia', rows: 8, seatsPerRow: 14),
      DemoSector('Balcão', rows: 3, seatsPerRow: 12),
    ],
  );
  static const parqueDoCais = DemoVenue(
    name: 'Parque do Cais',
    city: 'Recife',
    address: 'Av. do Cais, 1200',
    sectors: [
      DemoSector('Frente do palco', rows: 6, seatsPerRow: 20),
      DemoSector('Gramado', rows: 12, seatsPerRow: 24),
    ],
  );
  static const galpaoDasDocas = DemoVenue(
    name: 'Galpão das Docas',
    city: 'Recife',
    address: 'Rua das Docas, 88',
    sectors: [DemoSector('Mesas', rows: 10, seatsPerRow: 12)],
  );
  static const casaDaPraca = DemoVenue(
    name: 'Casa da Praça',
    city: 'Olinda',
    address: 'Praça do Coreto, 7',
    sectors: [DemoSector('Salão', rows: 7, seatsPerRow: 10)],
  );
  static const patioDaLadeira = DemoVenue(
    name: 'Pátio da Ladeira',
    city: 'Olinda',
    address: 'Ladeira do Farol, 30',
    sectors: [
      DemoSector('Camarote', rows: 2, seatsPerRow: 12),
      DemoSector('Arquibancada', rows: 9, seatsPerRow: 22),
    ],
  );
  static const casaDoBaiao = DemoVenue(
    name: 'Casa do Baião',
    city: 'João Pessoa',
    address: 'Rua da Sanfona, 45',
    sectors: [
      DemoSector('Mesa', rows: 4, seatsPerRow: 12),
      DemoSector('Mezanino', rows: 5, seatsPerRow: 16),
    ],
  );
  static const teatroDoFarol = DemoVenue(
    name: 'Teatro do Farol',
    city: 'João Pessoa',
    address: 'Av. do Mar, 210',
    sectors: [
      DemoSector('Plateia', rows: 9, seatsPerRow: 16),
      DemoSector('Balcão', rows: 4, seatsPerRow: 14),
    ],
  );
  static const arenaDaPraia = DemoVenue(
    name: 'Arena da Praia',
    city: 'João Pessoa',
    address: 'Av. do Mar, 980',
    sectors: [
      DemoSector('Cadeira', rows: 5, seatsPerRow: 20),
      // The 5,000 seats that the map has to walk over without a stumble.
      DemoSector('Arquibancada', rows: 50, seatsPerRow: 100),
    ],
  );
}
