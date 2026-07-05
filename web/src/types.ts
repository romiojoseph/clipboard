export type Clip = {
    id: number;
    content: string;
    pinned: boolean;
    saved: boolean;
    tags?: string;
    createdAt: string;
};
export type Settings = {
    recording: boolean;
};