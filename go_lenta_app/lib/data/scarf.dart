/// Размеры развёрнутого шарфа и области надписи на каждом конце.
const double scarfLengthMm = 1500;
const double scarfWidthMm = 100;
const double scarfPrintLengthMm = 380;

// The complete length includes one tassel at each pointed end. Coordinates
// below are measured from the outer ends, not from the start of the cloth.
const double scarfTasselMm = 100;
const double scarfPointMm = 38;
const double scarfPrintInsetMm = scarfTasselMm + scarfPointMm + 82;

const String scarfSize = '${scarfLengthMm ~/ 10} × ${scarfWidthMm ~/ 10} см';
const String scarfPrint = 'По ${scarfPrintLengthMm ~/ 10} см с каждого края';
