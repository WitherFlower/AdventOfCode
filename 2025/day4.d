import std.algorithm;
import std.array;
import std.stdio;
import std.format;
import std.typecons;
import std.string;
import std.math;

enum INPUT_FILE_PATH = "input/day4.txt";

void main() {
    part1();
    part2();
}

int countNeighbors(bool[][] grid, int x, int y) {
    int result = 0;
    for (int i = max(x - 1, 0); i <= min(x + 1, grid[0].length - 1); i++) {
    for (int j = max(y - 1, 0); j <= min(y + 1, grid.length - 1);    j++) {
        if (i == x && j == y) continue;
        if (grid[j][i]) result++;
    }}
    return result;
}

void loadGrid(out bool[][] grid) {
    File inputFile = File(INPUT_FILE_PATH, "r");
    foreach (size_t y, string line; inputFile.lines()) {
        grid ~= [[]];
        foreach (size_t x, char c; line.strip()) {
            grid[y] ~= (c == '@');
        }
    }
}

void part1() {
    bool[][] grid;
    loadGrid(grid);
    debug writefln("%([%(%d %)]%|\n%)", grid);
    int total = 0;
    for (int y = 0; y < grid.length; y++) {
        for (int x = 0; x < grid[0].length; x++) {
            if (countNeighbors(grid, x, y) < 4 && grid[y][x]) total++;
        }
    }
    writefln("part1 : %d", total);
}

void part2() {
    bool[][] grid;
    loadGrid(grid);
    debug writefln("%([%(%d %)]%|\n%)", grid);
    int total = 0;
    int subtotal = void;
    do {
        subtotal = 0;
        bool[][] newGrid = [];
        for (int y = 0; y < grid.length; y++) {
            newGrid ~= [[]];
            for (int x = 0; x < grid[0].length; x++) {
                if (countNeighbors(grid, x, y) < 4 && grid[y][x]) { subtotal++; newGrid[y] ~= 0; }
                else { newGrid[y] ~= grid[y][x]; }
            }
        }
        grid = newGrid;
        total += subtotal;
    } while (subtotal != 0);
    writefln("part2 : %d", total);
}
