module day03;

import core.stdc.stdio;

import utils;

struct TreeMap {
    @nogc:

/+

  |
  |   -->|   |<-- width (5)
  v      |   |
  -------#####<-- y = 0
         #####
  -------#####<-- y = height - 1
  ^      ^   ^
  |      |   |
  |      |   x = width - 1
  |      |
  |      x = 0
  |
  | height (3)

+/

    size_t width;
    size_t height;

    Array!bool data;

    bool get(size_t x, size_t y) {
        return data.asSlice[x + width * y];
    }
}

int countSquares(string map) @nogc {
    size_t lines = 0;
    foreach (line; map.split('\n')) {
        lines++;
        printf("{%.*s}\n", line.ilength, line.ptr,);
    }
    printf("Lines : %zu\n", lines);
    return 0;
}

void run03() @nogc {
    /+
    FILE* inputFile = fopen("input/03.txt", "r");
    assert(inputFile, "Could not open input file");
    scope(exit) fclose(inputFile);


    StringBuilder fileContents;
    scope(exit) fileContents.destroy();

    enum bufSize = 1024;
    char[bufSize] buf;

    while (!feof(inputFile)) {
        size_t bytesRead = fread(buf.ptr, 1, bufSize, inputFile);
        fileContents.append(cast(string)buf[0 .. bytesRead]);
    }

    fileContents.trimWhitespace();
    +/
    countSquares(
q"END
....
....
....
....
END"
    );
}
