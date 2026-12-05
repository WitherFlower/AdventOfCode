module day01;

import core.stdc.stdio;

import utils;

struct IntegerCount {
    int value;
    int count;
}

void run01() @nogc {
    FILE* inputFile = fopen("input/01.txt", "r");
    scope(exit) fclose(inputFile);

    StringBuilder fileContents;
    scope(exit) fileContents.destroy();

    enum bufSize = 1024;
    char[bufSize] buf;

    while (!feof(inputFile)) {
        size_t bytesRead = fread(buf.ptr, 1, bufSize, inputFile);
        fileContents.append(cast(string)buf[0 .. bytesRead]);
    }

    string sv = fileContents.getStringView();

    Array!IntegerCount counts;
    scope(exit) counts.destroy();

    int currentInt = 0;
    foreach (char c; sv) {
        if (c < '0' || c > '9') {

            long i = counts.range.indexOf((IntegerCount c) => c.value == currentInt);

            if (i == -1)
                counts.append(IntegerCount(value: currentInt, count: 1));
            else
                counts.asSlice[i].count++;
            currentInt = 0;
            continue;
        }
        currentInt *= 10;
        currentInt += (c - '0');
    }

    counts.range.sort((IntegerCount a, IntegerCount b) => a.count > b.count);

    int result = 1;
    foreach (i, c; counts.asSlice) {
        if (i >= 3) break;
        result *= c.value;
    }
    printf("Part 1 result : %d\n", result);

    int result2 = 1;
    foreach_reverse (i, c; counts.asSlice) {
        if (i < counts.asSlice.length - 3) break;
        result2 *= c.value;
    }
    printf("Part 2 result : %d\n", result2);
}
