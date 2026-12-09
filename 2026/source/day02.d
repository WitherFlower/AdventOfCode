module day02;

import core.stdc.stdio;

import utils;

char symbolToInt(char c) @nogc {
    final switch(c) {
        case 'r': return 0;
        case 'o': return 1;
        case 'y': return 2;
        case 'g': return 3;
        case 'b': return 4;
        case 'v': return 5;
    }
}

int getProgramDistance(string program) @nogc {
    char cursor = 0;
    int distance = 0;
    foreach (char c; program) {
        if (c == '\n') break;
        char val = symbolToInt(c);
        distance += (val - cursor) + ((val <= cursor) ? 6 : 0);
        cursor = val;
        /+
            r  o  y  g  b  v
            0  1  2  3  4  5

            r -> r => 6 == (r - r + 6) , r >= r
            r -> o => 1 == (o - r)     , r < 0
            b -> r => 2 == (r - b + 6) , b >= r
        +/
    }
    return distance;
}

static assert(getProgramDistance("r")  == 6);
static assert(getProgramDistance("ro")  == 7);
static assert(getProgramDistance("obbvb")  == 16);
static assert(getProgramDistance("roygbv") == 11);
static assert(getProgramDistance("vbgyor") == 30);
static assert(getProgramDistance("vvvvvv") == 35);

int maximumDistance(string program) @nogc {
    StringBuilder sortedProgramString;
    scope(exit) sortedProgramString.destroy();

    sortedProgramString.append(program);

    int weight(char c) {
        int result = symbolToInt(c);
        if (result == 0) return 6;
        return result;
    }

    sortedProgramString.data.range.sort((char a, char b) => weight(a) > weight(b));

    return getProgramDistance(sortedProgramString.getStringView());
}

void run02() @nogc {
    FILE* inputFile = fopen("input/02.txt", "r");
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

    string sv = fileContents.getStringView();
    printf("Part 1 : %d\n", getProgramDistance(sv));

    assert(maximumDistance("rybryb") == 32);
    assert(maximumDistance("vrvbvg") == 33);
    assert(maximumDistance("groovyyoyo") == 55);
    assert(maximumDistance("roygbvroygbvroygbv") == 103);

    printf("Part 2 : %d\n", maximumDistance(sv));
}
