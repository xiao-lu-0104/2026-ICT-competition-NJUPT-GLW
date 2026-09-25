import sys

def bin2mem(infile, outfile):
  with open(infile, 'rb') as f:
    data = f.read()

  while len(data) % 4 != 0:
    data += b'\x00'

  with open(outfile, 'w') as f:
    for i in range(0, len(data), 4):
      word = int.from_bytes(data[i:i+4], 'little')
      f.write(f'{word:08x}\n')

if __name__ == '__main__':
  if len(sys.argv) != 3:
    print('usage : bin2mem.py input.bin output.mem')
    sys.exit(1)

  bin2mem(sys.argv[1], sys.argv[2])